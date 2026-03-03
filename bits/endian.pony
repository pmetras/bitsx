primitive Endian
  """
  General-purpose endianness utilities to read/write unsigned integers from/to
  byte arrays. Detection of host endianness is done at compile-time using
  `ifdef`.
  """

  fun is_little_endian(): Bool =>
    """
    Returns true if the platform is Little-Endian.
    Detection is done at compile-time using `ifdef`.
    """
    ifdef littleendian then true else false end


  fun is_big_endian(): Bool =>
    """
    Returns true if the platform is Big-Endian.
    Detection is done at compile-time using `ifdef`.
    """
    ifdef bigendian then true else false end


  // -- Little Endian Writing --

  fun write_u16_le(v: U16, arr: Array[U8] ref) =>
    """
    Write a 16-bit unsigned integer in Little-Endian order into `arr`.
    """
    ifdef littleendian then
      _write_host16(v, arr)
    else
      _write_host16(v.bswap(), arr)
    end


  fun write_u32_le(v: U32, arr: Array[U8] ref) =>
    """
    Write a 32-bit unsigned integer in Little-Endian order into `arr`.
    """
    ifdef littleendian then
      _write_host32(v, arr)
    else
      _write_host32(v.bswap(), arr)
    end


  fun write_u64_le(v: U64, arr: Array[U8] ref) =>
    """
    Write a 64-bit unsigned integer in Little-Endian order into `arr`.
    """
    ifdef littleendian then
      _write_host64(v, arr)
    else
      _write_host64(v.bswap(), arr)
    end


  fun write_u128_le(v: U128, arr: Array[U8] ref) =>
    """
    Write a 128-bit unsigned integer in Little-Endian order into `arr`.
    """
    ifdef littleendian then
      _write_host128(v, arr)
    else
      _write_host128(v.bswap(), arr)
    end


  // -- Little Endian Reading --

  fun read_u16_le(arr: Array[U8] box, offset: USize): U16 ? =>
    """
    Read a 16-bit unsigned integer in Little-Endian order from `arr` starting
    at `offset`.
    """
    ifdef littleendian then
      _read_host16(arr, offset)?
    else
      _read_host16(arr, offset)?.bswap()
    end


  fun read_u32_le(arr: Array[U8] box, offset: USize): U32 ? =>
    """
    Read a 32-bit unsigned integer in Little-Endian order from `arr` starting
    at `offset`.
    """
    ifdef littleendian then
      _read_host32(arr, offset)?
    else
      _read_host32(arr, offset)?.bswap()
    end


  fun read_u64_le(arr: Array[U8] box, offset: USize): U64 ? =>
    """
    Read a 64-bit unsigned integer in Little-Endian order from `arr` starting
    at `offset`.
    """
    ifdef littleendian then
      _read_host64(arr, offset)?
    else
      _read_host64(arr, offset)?.bswap()
    end


  fun read_u128_le(arr: Array[U8] box, offset: USize): U128 ? =>
    """
    Read a 128-bit unsigned integer in Little-Endian order from `arr` starting
    at `offset`.
    """
    ifdef littleendian then
      _read_host128(arr, offset)?
    else
      _read_host128(arr, offset)?.bswap()
    end


  // -- Big Endian Writing --

  fun write_u16_be(v: U16, arr: Array[U8] ref) =>
    """
    Write a 16-bit unsigned integer in Big-Endian order into `arr`.
    """
    ifdef bigendian then
      _write_host16(v, arr)
    else
      _write_host16(v.bswap(), arr)
    end


  fun write_u32_be(v: U32, arr: Array[U8] ref) =>
    """
    Write a 32-bit unsigned integer in Big-Endian order into `arr`.
    """
    ifdef bigendian then
      _write_host32(v, arr)
    else
      _write_host32(v.bswap(), arr)
    end


  fun write_u64_be(v: U64, arr: Array[U8] ref) =>
    """
    Write a 64-bit unsigned integer in Big-Endian order into `arr`.
    """
    ifdef bigendian then
      _write_host64(v, arr)
    else
      _write_host64(v.bswap(), arr)
    end


  fun write_u128_be(v: U128, arr: Array[U8] ref) =>
    """
    Write a 128-bit unsigned integer in Big-Endian order into `arr`.
    """
    ifdef bigendian then
      _write_host128(v, arr)
    else
      _write_host128(v.bswap(), arr)
    end


  // -- Big Endian Reading --

  fun read_u16_be(arr: Array[U8] box, offset: USize): U16 ? =>
    """
    Read a 16-bit unsigned integer in Big-Endian order from `arr` starting
    at `offset`.
    """
    ifdef bigendian then
      _read_host16(arr, offset)?
    else
      _read_host16(arr, offset)?.bswap()
    end


  fun read_u32_be(arr: Array[U8] box, offset: USize): U32 ? =>
    """
    Read a 32-bit unsigned integer in Big-Endian order from `arr` starting
    at `offset`.
    """
    ifdef bigendian then
      _read_host32(arr, offset)?
    else
      _read_host32(arr, offset)?.bswap()
    end


  fun read_u64_be(arr: Array[U8] box, offset: USize): U64 ? =>
    """
    Read a 64-bit unsigned integer in Big-Endian order from `arr` starting
    at `offset`.
    """
    ifdef bigendian then
      _read_host64(arr, offset)?
    else
      _read_host64(arr, offset)?.bswap()
    end


  fun read_u128_be(arr: Array[U8] box, offset: USize): U128 ? =>
    """
    Read a 128-bit unsigned integer in Big-Endian order from `arr` starting
    at `offset`.
    """
    ifdef bigendian then
      _read_host128(arr, offset)?
    else
      _read_host128(arr, offset)?.bswap()
    end


  // -- Host Memory Order Writing --

  fun _write_host16(v: U16, arr: Array[U8] ref) =>
    """
    Write a 16-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr.push(v.u8())
      arr.push((v >> 8).u8())
    else
      arr.push((v >> 8).u8())
      arr.push(v.u8())
    end


  fun _write_host32(v: U32, arr: Array[U8] ref) =>
    """
    Write a 32-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr.push(v.u8())
      arr.push((v >> 8).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 24).u8())
    else
      arr.push((v >> 24).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 8).u8())
      arr.push(v.u8())
    end


  fun _write_host64(v: U64, arr: Array[U8] ref) =>
    """
    Write a 64-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr.push(v.u8())
      arr.push((v >> 8).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 24).u8())
      arr.push((v >> 32).u8())
      arr.push((v >> 40).u8())
      arr.push((v >> 48).u8())
      arr.push((v >> 56).u8())
    else
      arr.push((v >> 56).u8())
      arr.push((v >> 48).u8())
      arr.push((v >> 40).u8())
      arr.push((v >> 32).u8())
      arr.push((v >> 24).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 8).u8())
      arr.push(v.u8())
    end


  fun _write_host128(v: U128, arr: Array[U8] ref) =>
    """
    Write a 128-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr.push(v.u8())
      arr.push((v >> 8).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 24).u8())
      arr.push((v >> 32).u8())
      arr.push((v >> 40).u8())
      arr.push((v >> 48).u8())
      arr.push((v >> 56).u8())
      arr.push((v >> 64).u8())
      arr.push((v >> 72).u8())
      arr.push((v >> 80).u8())
      arr.push((v >> 88).u8())
      arr.push((v >> 96).u8())
      arr.push((v >> 104).u8())
      arr.push((v >> 112).u8())
      arr.push((v >> 120).u8())
    else
      arr.push((v >> 120).u8())
      arr.push((v >> 112).u8())
      arr.push((v >> 104).u8())
      arr.push((v >> 96).u8())
      arr.push((v >> 88).u8())
      arr.push((v >> 80).u8())
      arr.push((v >> 72).u8())
      arr.push((v >> 64).u8())
      arr.push((v >> 56).u8())
      arr.push((v >> 48).u8())
      arr.push((v >> 40).u8())
      arr.push((v >> 32).u8())
      arr.push((v >> 24).u8())
      arr.push((v >> 16).u8())
      arr.push((v >> 8).u8())
      arr.push(v.u8())
    end


  // -- Host Memory Order Reading --

  fun _read_host16(arr: Array[U8] box, offset: USize): U16 ? =>
    """
    Read a 16-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr(offset)?.u16() or (arr(offset + 1)?.u16() << 8)
    else
      (arr(offset)?.u16() << 8) or arr(offset + 1)?.u16()
    end


  fun _read_host32(arr: Array[U8] box, offset: USize): U32 ? =>
    """
    Read a 32-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr(offset)?.u32() or
      (arr(offset + 1)?.u32() << 8) or
      (arr(offset + 2)?.u32() << 16) or
      (arr(offset + 3)?.u32() << 24)
    else
      (arr(offset)?.u32() << 24) or
      (arr(offset + 1)?.u32() << 16) or
      (arr(offset + 2)?.u32() << 8) or
      arr(offset + 3)?.u32()
    end


  fun _read_host64(arr: Array[U8] box, offset: USize): U64 ? =>
    """
    Read a 64-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr(offset)?.u64() or
      (arr(offset + 1)?.u64() << 8) or
      (arr(offset + 2)?.u64() << 16) or
      (arr(offset + 3)?.u64() << 24) or
      (arr(offset + 4)?.u64() << 32) or
      (arr(offset + 5)?.u64() << 40) or
      (arr(offset + 6)?.u64() << 48) or
      (arr(offset + 7)?.u64() << 56)
    else
      (arr(offset)?.u64() << 56) or
      (arr(offset + 1)?.u64() << 48) or
      (arr(offset + 2)?.u64() << 40) or
      (arr(offset + 3)?.u64() << 32) or
      (arr(offset + 4)?.u64() << 24) or
      (arr(offset + 5)?.u64() << 16) or
      (arr(offset + 6)?.u64() << 8) or
      arr(offset + 7)?.u64()
    end


  fun _read_host128(arr: Array[U8] box, offset: USize): U128 ? =>
    """
    Read a 128-bit unsigned integer in host memory order.
    """
    ifdef littleendian then
      arr(offset)?.u128() or
      (arr(offset + 1)?.u128() << 8) or
      (arr(offset + 2)?.u128() << 16) or
      (arr(offset + 3)?.u128() << 24) or
      (arr(offset + 4)?.u128() << 32) or
      (arr(offset + 5)?.u128() << 40) or
      (arr(offset + 6)?.u128() << 48) or
      (arr(offset + 7)?.u128() << 56) or
      (arr(offset + 8)?.u128() << 64) or
      (arr(offset + 9)?.u128() << 72) or
      (arr(offset + 10)?.u128() << 80) or
      (arr(offset + 11)?.u128() << 88) or
      (arr(offset + 12)?.u128() << 96) or
      (arr(offset + 13)?.u128() << 104) or
      (arr(offset + 14)?.u128() << 112) or
      (arr(offset + 15)?.u128() << 120)
    else
      (arr(offset)?.u128() << 120) or
      (arr(offset + 1)?.u128() << 112) or
      (arr(offset + 2)?.u128() << 104) or
      (arr(offset + 3)?.u128() << 96) or
      (arr(offset + 4)?.u128() << 88) or
      (arr(offset + 5)?.u128() << 80) or
      (arr(offset + 6)?.u128() << 72) or
      (arr(offset + 7)?.u128() << 64) or
      (arr(offset + 8)?.u128() << 56) or
      (arr(offset + 9)?.u128() << 48) or
      (arr(offset + 10)?.u128() << 40) or
      (arr(offset + 11)?.u128() << 32) or
      (arr(offset + 12)?.u128() << 24) or
      (arr(offset + 13)?.u128() << 16) or
      (arr(offset + 14)?.u128() << 8) or
      arr(offset + 15)?.u128()
    end


  // -- Byte Swapping --

  fun swap_u16(v: U16): U16 =>
    """
    Swap bytes of a 16-bit unsigned integer.
    """
    v.bswap()


  fun swap_u32(v: U32): U32 =>
    """
    Swap bytes of a 32-bit unsigned integer.
    """
    v.bswap()


  fun swap_u64(v: U64): U64 =>
    """
    Swap bytes of a 64-bit unsigned integer.
    """
    v.bswap()


  fun swap_u128(v: U128): U128 =>
    """
    Swap bytes of a 128-bit unsigned integer.
    """
    v.bswap()
