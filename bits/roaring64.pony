use "collections"

primitive Roaring64Serializer
  """
  Serializer for the [64-bit Roaring Bitmap format](https://github.com/RoaringBitmap/RoaringFormatSpec/tree/master?tab=readme-ov-file#extension-for-64-bit-implementations).
  Partitions the 64-bit space into 32-bit chunks, each serialized as a 32-bit Roaring bitmap.

  Example of use:
  ```pony
  use "files"

  // Create a BitSet and serialize it to a file
  let bs = BitSet.create()
  bs.set(1)
  bs.set(1234567890123) // High index > 2^32

  let data: Array[U8] = Roaring64Serializer.to_bytes(bs)

  let path = FilePath(auth, "my_bitset_64.roaring")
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
      let bs2 = Roaring64Serializer.from_bytes(read_data)?
      // Use bs2...
    end
    file.dispose()
  end
  ```
  """

  fun to_bytes(bs: BitSet box): Array[U8] =>
    """
    Serialize the `BitSet` to an `Array[U8]`.
    Format:
    - U64: number of 32-bit chunks
    - For each chunk:
      - U32: chunk key (top 32 bits)
      - Serialized 32-bit Roaring bitmap
    """
    let result = Array[U8]
    
    // Group and serialize chunks
    let serialized_chunks = Array[(U32, Array[U8])]
    var current_chunk_key: (U32 | None) = None
    var current_chunk_bs = BitSet.create()

    let cts = bs._get_containers()
    for base in cts.keys() do
      let chunk_key = (base >> 16).u32()
      let lower_base = (base and 0xFFFF).usize()

      match cts.get(base)
      | let container: _Container box =>
        let cloned_container: _Container = match container
        | let ba: _BitArray box => ba.clone_with_base(lower_base)
        | let br: _BitRange box => br.clone_with_base(lower_base)
        | let rle: _BitRLE box => rle.clone_with_base(lower_base)
        end

        match current_chunk_key
        | let k: U32 if k == chunk_key =>
          current_chunk_bs._get_containers().insert(lower_base, consume cloned_container)
        | let k: U32 =>
          serialized_chunks.push((k, Roaring32Serializer.to_bytes(current_chunk_bs)))
          current_chunk_key = chunk_key
          current_chunk_bs = BitSet.create()
          current_chunk_bs._get_containers().insert(lower_base, consume cloned_container)
        | None =>
          current_chunk_key = chunk_key
          current_chunk_bs._get_containers().insert(lower_base, consume cloned_container)
        end
      end
    end

    match current_chunk_key
    | let k: U32 =>
      serialized_chunks.push((k, Roaring32Serializer.to_bytes(current_chunk_bs)))
    end

    // Write number of chunks
    Endian.write_u64_le(serialized_chunks.size().u64(), result)

    // Write chunks
    for (key, data) in serialized_chunks.values() do
      Endian.write_u32_le(key, result)
      result.append(data)
    end

    result


  fun from_bytes(data: Array[U8] box): BitSet ? =>
    """
    De-serialize a `BitSet` from an `Array[U8]`.
    """
    if data.size() < 8 then error end
    
    let num_chunks = Endian.read_u64_le(data, 0)?.usize()
    // Minimum chunk size: 4 (key) + 8 (min 32-bit Roaring bitmap) = 12 bytes
    if data.size() < (8 + (12 * num_chunks)) then error end

    var pos: USize = 8
    
    let bs = BitSet.create()
    for i in Range(0, num_chunks) do
      let key = Endian.read_u32_le(data, pos)?
      pos = pos + 4
      
      // Calculate chunk size from its header
      let chunk_size = _Roaring32HeaderHelper.get_serialized_size(data, pos)?
      if (pos + chunk_size) > data.size() then error end
      
      let chunk_data = Array[U8].create(chunk_size)
      chunk_data.append(data, pos, chunk_size)
      pos = pos + chunk_size
      
      let chunk_bs = Roaring32Serializer.from_bytes(chunk_data)?
      // Merge chunk_bs into bs by shifting bases
      let chunk_cts = chunk_bs._get_containers()
      for lower_base in chunk_cts.keys() do
        match chunk_cts.get(lower_base)
        | let container: _Container =>
          let absolute_base = (key.usize() << 16) or lower_base
          let adjusted_container: _Container = match container
          | let ba: _BitArray => ba.clone_with_base(absolute_base)
          | let br: _BitRange => br.clone_with_base(absolute_base)
          | let rle: _BitRLE => rle.clone_with_base(absolute_base)
          end
          bs._get_containers().insert(absolute_base, consume adjusted_container)
        end
      end
    end
    
    bs
