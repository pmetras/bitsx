primitive RoaringSerializer
  """
  Common serializer and de-serializer for Roaring Bitmaps.
  Automatically detects whether the data is in 32-bit or 64-bit format during
  de-serialization, and chooses the most efficient format during serialization.

  See: [Roaring Format Specification](https://github.com/RoaringBitmap/RoaringFormatSpec)

  Example of use:
  ```pony
  let bs = BitSet.create()
  bs.set(123)
  bs.set(1234567890123)

  // Automatically chooses 64-bit format due to high index
  let data = RoaringSerializer.to_bytes(bs)

  // Automatically detects 64-bit format and restores the bitset
  try
    let bs2 = RoaringSerializer.from_bytes(data)?
  end
  ```
  """

  fun to_bytes(bs: BitSet box): Array[U8] =>
    """
    Serialize a `BitSet` to an `Array[U8]`.
    Chooses the standard 32-bit format if all set bits are below 2^32,
    otherwise uses the partitioned 64-bit format.
    """
    let is_32bit = try
      bs.max()? < 0x100000000
    else
      true // Empty BitSet
    end

    if is_32bit then
      Roaring32Serializer.to_bytes(bs)
    else
      Roaring64Serializer.to_bytes(bs)
    end


  fun from_bytes(data: Array[U8] box): BitSet ? =>
    """
    De-serialize a `BitSet` from an `Array[U8]`.
    Automatically detects if the data is in 32-bit or 64-bit Roaring format
    by checking the initial header/cookie.
    """
    if data.size() < 2 then
      error
    end

    // 32-bit Roaring Bitmaps always start with 0x303A or 0x303B
    let first_u16 = Endian.read_u16_le(data, 0)?
    if (first_u16 == 0x303A) or (first_u16 == 0x303B) then
      Roaring32Serializer.from_bytes(data)?
    else
      Roaring64Serializer.from_bytes(data)?
    end
