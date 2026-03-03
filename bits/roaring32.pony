use "collections"

primitive Roaring32Serializer
  """
  Serializer for the standard [32-bit Roaring Bitmap format](https://github.com/RoaringBitmap/RoaringFormatSpec/tree/master?tab=readme-ov-file#standard-32-bit-roaring-bitmap).
  Supports export and import of `BitSet` objects, limited to the 32-bit range.

  Example of use:
  ```pony
  use "files"

  // Create a BitSet and serialize it to a file
  let bs = BitSet.create()
  bs.set(1)
  bs.set(100)
  bs.set(100000)

  let data: Array[U8] = Roaring32Serializer.to_bytes(bs)

  let path = FilePath(auth, "my_bitset.roaring")
  match CreateFile(path)
  | let file: File =>
    file.write(data)
    file.dispose()
  end

  // Read a BitSet back from a file
  match OpenFile(path)
  | let file: File =>
    let read_data = file.read(file.size())
    try
      let bs2 = Roaring32Serializer.from_bytes(read_data)?
      // Use bs2...
    end
    file.dispose()
  end
  ```
  """

  fun to_bytes(bs: BitSet box): Array[U8] =>
    """
    Serialize the `BitSet` to an `Array[U8]` in the standard 32-bit Roaring format.
    Only containers with a base within the 32-bit range (base < 65536) are exported.
    This implementation always includes the Offset Header for compatibility.
    """
    // 1. Identify containers to export (base < 65536)
    let containers = Array[(U16, _Container box)]
    var has_runs = false
    
    let cts = bs._get_containers()
    for base in cts.keys() do
      if base < 65536 then
        match cts.get(base)
        | let container: _Container box =>
          containers.push((base.u16(), container))
          match container
          | let _: _BitRLE box => has_runs = true
          end
        end
      end
    end

    let n = containers.size()
    let result = Array[U8]

    // 2. Write Header
    if has_runs then
      // Cookie: 12347 (0x303B) in lower 16 bits, (n-1) in upper 16 bits
      let cookie = 0x303B or ((n.u32() - 1) << 16)
      Endian.write_u32_le(cookie, result)
      
      // Run Indicators
      var current_byte: U8 = 0
      for idx in Range(0, n) do
        try
          (let _, let container) = containers(idx)?
          match container
          | let _: _BitRLE box =>
            current_byte = current_byte or (1 << (idx % 8).u8())
          end
          if ((idx + 1) % 8) == 0 then
            result.push(current_byte)
            current_byte = 0
          end
        end
      end
      if (n % 8) != 0 then
        result.push(current_byte)
      end
    else
      // Cookie: 12346 (0x303A)
      Endian.write_u32_le(0x303A, result)
      Endian.write_u32_le(n.u32(), result)
    end

    if n == 0 then
      return result
    end

    // 3. Descriptive Header
    for (base_key, container) in containers.values() do
      Endian.write_u16_le(base_key, result)
      Endian.write_u16_le((container.cardinality() - 1).u16(), result)
    end

    // 4. Offset Header (Always included for compatibility with Java/CRoaring)
    let offset_header_start = result.size()
    // Placeholder for offsets
    for idx in Range(0, 4 * n) do
      result.push(0)
    end

    // 5. Container Data
    var current_offset = result.size()
    for idx in Range(0, n) do
      try
        (let _, let container) = containers(idx)?
        
        // Write offset to header
        let off_pos = offset_header_start + (idx * 4)
        result(off_pos)? = (current_offset.u32() and 0xFF).u8()
        result(off_pos + 1)? = ((current_offset.u32() >> 8) and 0xFF).u8()
        result(off_pos + 2)? = ((current_offset.u32() >> 16) and 0xFF).u8()
        result(off_pos + 3)? = ((current_offset.u32() >> 24) and 0xFF).u8()

        match container
        | let ba: _BitArray box =>
          for rel in ba._get_bits().values() do
            Endian.write_u16_le(rel, result)
          end
          current_offset = current_offset + (ba._get_bits().size() * 2)
        | let br: _BitRange box =>
          for word in br._get_bitmap()._get_bits_array().values() do
            Endian.write_u64_le(word, result)
          end
          current_offset = current_offset + 8192
        | let rle: _BitRLE box =>
          Endian.write_u16_le(rle._get_runs().size().u16(), result)
          for run in rle._get_runs().values() do
            Endian.write_u16_le(run._1, result)
            Endian.write_u16_le((run._2 - 1).u16(), result)
          end
          current_offset = current_offset + 2 + (rle._get_runs().size() * 4)
        end
      end
    end

    result


  fun from_bytes(data: Array[U8] box): BitSet ? =>
    """
    De-serialize a `BitSet` from an `Array[U8]` in the standard 32-bit Roaring format.
    """
    if data.size() < 4 then error end

    let cookie = Endian.read_u32_le(data, 0)?
    let has_runs = (cookie and 0xFFFF) == 0x303B
    
    var num_containers: USize = 0
    var header_pos: USize = 0

    if has_runs then
      num_containers = (cookie >> 16).usize() + 1
      header_pos = 4
      
      // Basic size check: headers + run indicators
      let min_header_size = header_pos + ((num_containers + 7) / 8) + (4 * num_containers)
      if data.size() < min_header_size then error end

      // Run Indicators
      let is_run = Array[Bool].init(false, num_containers)
      for idx in Range(0, num_containers) do
        let byte_pos = header_pos + (idx / 8)
        let bit_pos = (idx % 8).u8()
        if (data(byte_pos)? and (1 << bit_pos)) != 0 then
          is_run(idx)? = true
        end
      end
      header_pos = header_pos + ((num_containers + 7) / 8)
      
      // Descriptive Header
      let keys = Array[U16].create(num_containers)
      let cards = Array[USize].create(num_containers)
      for idx in Range(0, num_containers) do
        keys.push(Endian.read_u16_le(data, header_pos + (idx * 4))?)
        cards.push(Endian.read_u16_le(data, header_pos + (idx * 4) + 2)?.usize() + 1)
      end
      header_pos = header_pos + (4 * num_containers)
      
      // Offset Header
      if (header_pos + (4 * num_containers)) <= data.size() then
        let first_offset = Endian.read_u32_le(data, header_pos)?.usize()
        if first_offset == (header_pos + (4 * num_containers)) then
          // Offset Header IS present
          let offsets = Array[USize].create(num_containers)
          var prev_offset: USize = 0
          for idx in Range(0, num_containers) do
            let off = Endian.read_u32_le(data, header_pos + (idx * 4))?.usize()
            if (off < prev_offset) or (off >= data.size()) then error end
            offsets.push(off)
            prev_offset = off
          end
          header_pos = header_pos + (4 * num_containers)
          
          let bs = BitSet.create()
          for idx in Range(0, num_containers) do
            let key = keys(idx)?
            let card = cards(idx)?
            let offset = offsets(idx)?
            let base = key.usize()
            
            if is_run(idx)? then
              let num_runs = Endian.read_u16_le(data, offset)?.usize()
              let rle = _BitRLE.create(base)
              var pos = offset + 2
              for r in Range(0, num_runs) do
                let start = Endian.read_u16_le(data, pos)?
                let len = Endian.read_u16_le(data, pos + 2)?.usize() + 1
                if (start.usize() + len) > 65536 then error end
                rle._get_runs().push((start, len))
                pos = pos + 4
              end
              bs._get_containers().insert(base, rle)
            else
              if card <= 4096 then
                let ba = _BitArray.create(base, card)
                var pos = offset
                for c in Range(0, card) do
                  ba._get_bits().push(Endian.read_u16_le(data, pos)?)
                  pos = pos + 2
                end
                bs._get_containers().insert(base, ba)
              else
                let br = _BitRange.create(base)
                var pos = offset
                br._get_bitmap()._get_bits_array().clear()
                for w in Range(0, 1024) do
                  br._get_bitmap()._get_bits_array().push(Endian.read_u64_le(data, pos)?)
                  pos = pos + 8
                end
                bs._get_containers().insert(base, br)
              end
            end
          end
          return bs
        end
      end

      // NO Offset Header
      var pos = header_pos
      let bs = BitSet.create()
      for idx in Range(0, num_containers) do
        let key = keys(idx)?
        let card = cards(idx)?
        let base = key.usize()
        
        if is_run(idx)? then
          let num_runs = Endian.read_u16_le(data, pos)?.usize()
          let rle = _BitRLE.create(base)
          pos = pos + 2
          for r in Range(0, num_runs) do
            let start = Endian.read_u16_le(data, pos)?
            let len = Endian.read_u16_le(data, pos + 2)?.usize() + 1
            if (start.usize() + len) > 65536 then error end
            rle._get_runs().push((start, len))
            pos = pos + 4
          end
          bs._get_containers().insert(base, rle)
        else
          if card <= 4096 then
            let ba = _BitArray.create(base, card)
            for c in Range(0, card) do
              ba._get_bits().push(Endian.read_u16_le(data, pos)?)
              pos = pos + 2
            end
            bs._get_containers().insert(base, ba)
          else
            let br = _BitRange.create(base)
            br._get_bitmap()._get_bits_array().clear()
            for w in Range(0, 1024) do
              br._get_bitmap()._get_bits_array().push(Endian.read_u64_le(data, pos)?)
              pos = pos + 8
            end
            bs._get_containers().insert(base, br)
          end
        end
      end
      return bs
    else
      // NO RUNS (0x303A)
      if cookie != 0x303A then error end
      num_containers = Endian.read_u32_le(data, 4)?.usize()
      header_pos = 8
      
      if num_containers == 0 then
        return BitSet.create()
      end

      // Basic size check: headers + offsets
      let min_header_size = header_pos + (8 * num_containers)
      if data.size() < min_header_size then error end

      // Descriptive Header
      let keys = Array[U16].create(num_containers)
      let cards = Array[USize].create(num_containers)
      for idx in Range(0, num_containers) do
        keys.push(Endian.read_u16_le(data, header_pos + (idx * 4))?)
        cards.push(Endian.read_u16_le(data, header_pos + (idx * 4) + 2)?.usize() + 1)
      end
      header_pos = header_pos + (4 * num_containers)

      // Offset Header
      let offsets = Array[USize].create(num_containers)
      var prev_offset: USize = 0
      for idx in Range(0, num_containers) do
        let off = Endian.read_u32_le(data, header_pos + (idx * 4))?.usize()
        if (off < prev_offset) or (off >= data.size()) then error end
        offsets.push(off)
        prev_offset = off
      end
      header_pos = header_pos + (4 * num_containers)

      let bs = BitSet.create()
      for idx in Range(0, num_containers) do
        let key = keys(idx)?
        let card = cards(idx)?
        let offset = offsets(idx)?
        let base = key.usize()

        if card <= 4096 then
          // Array Container
          let ba = _BitArray.create(base, card)
          var pos = offset
          for c in Range(0, card) do
            ba._get_bits().push(Endian.read_u16_le(data, pos)?)
            pos = pos + 2
          end
          bs._get_containers().insert(base, ba)
        else
          // Bitmap Container
          let br = _BitRange.create(base)
          var pos = offset
          br._get_bitmap()._get_bits_array().clear()
          for w in Range(0, 1024) do
            br._get_bitmap()._get_bits_array().push(Endian.read_u64_le(data, pos)?)
            pos = pos + 8
          end
          bs._get_containers().insert(base, br)
        end
      end
      return bs
    end


primitive _Roaring32HeaderHelper
  fun get_serialized_size(data: Array[U8] box, start_pos: USize): USize ? =>
    """
    Calculate the total size in bytes of a serialized 32-bit Roaring bitmap
    starting at `start_pos` in `data`.
    """
    if data.size() < (start_pos + 4) then error end
    let cookie = Endian.read_u32_le(data, start_pos)?
    let has_runs = (cookie and 0xFFFF) == 0x303B
    
    var num_containers: USize = 0
    var header_pos: USize = start_pos

    if has_runs then
      num_containers = (cookie >> 16).usize() + 1
      header_pos = header_pos + 4
      
      // Run Indicators
      let run_indicators_len = (num_containers + 7) / 8
      let run_indicators_pos = header_pos
      header_pos = header_pos + run_indicators_len
      
      // Descriptive Header
      let descriptive_header_pos = header_pos
      header_pos = header_pos + (4 * num_containers)
      
      // Offset Header check
      if (header_pos + 4) <= data.size() then
        let first_offset = Endian.read_u32_le(data, header_pos)?.usize()
        let relative_header_pos = header_pos - start_pos
        if first_offset == (relative_header_pos + (4 * num_containers)) then
          // Offset header present
          header_pos = header_pos + (4 * num_containers)
        end
      end
      
      // Sum up container sizes
      var current_pos = header_pos
      for idx in Range(0, num_containers) do
        let is_run = (data(run_indicators_pos + (idx / 8))? and (1 << (idx % 8).u8())) != 0
        let card = Endian.read_u16_le(data, descriptive_header_pos + (idx * 4) + 2)?.usize() + 1
        
        if is_run then
          let num_runs = Endian.read_u16_le(data, current_pos)?.usize()
          current_pos = current_pos + 2 + (num_runs * 4)
        else
          if card <= 4096 then
            current_pos = current_pos + (card * 2)
          else
            current_pos = current_pos + 8192
          end
        end
      end
      return current_pos - start_pos
    else
      // NO RUNS
      if (start_pos + 8) > data.size() then error end
      num_containers = Endian.read_u32_le(data, start_pos + 4)?.usize()
      header_pos = header_pos + 8
      
      if num_containers == 0 then
        return 8
      end
      
      let descriptive_header_pos = header_pos
      header_pos = header_pos + (4 * num_containers)
      
      // Offset Header ALWAYS present for 0x303A
      header_pos = header_pos + (4 * num_containers)
      
      // Calculate data size
      var current_pos = header_pos
      for idx in Range(0, num_containers) do
        let card = Endian.read_u16_le(data, descriptive_header_pos + (idx * 4) + 2)?.usize() + 1
        if card <= 4096 then
          current_pos = current_pos + (card * 2)
        else
          current_pos = current_pos + 8192
        end
      end
      return current_pos - start_pos
    end
