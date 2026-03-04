use "pony_test"
use "collections"

use "../collectionsx"
use "../bitsx"

primitive RoaringTests is TestList
  fun tag tests(test: PonyTest) =>
    test(_TestEndian)
    test(_TestRoaring32Empty)
    test(_TestRoaring32Sparse)
    test(_TestRoaring32Dense)
    test(_TestRoaring32RLE)
    test(_TestRoaring64)
    test(_TestRoaringAutoDetect)


class iso _TestEndian is UnitTest
  fun name(): String => "roaring/Endian"


  fun apply(h: TestHelper) =>
    let arr = Array[U8]
    Endian.write_u16_le(0x1234, arr)
    Endian.write_u32_le(0x12345678, arr)
    Endian.write_u64_le(0x1122334455667788, arr)
    Endian.write_u128_le(0x11223344556677889900AABBCCDDEEFF, arr)
    
    try
      h.assert_eq[U16](0x1234, Endian.read_u16_le(arr, 0)?)
      h.assert_eq[U32](0x12345678, Endian.read_u32_le(arr, 2)?)
      h.assert_eq[U64](0x1122334455667788, Endian.read_u64_le(arr, 6)?)
      h.assert_eq[U128](0x11223344556677889900AABBCCDDEEFF, Endian.read_u128_le(arr, 14)?)
    else
      h.fail("Endian read failed")
    end

    let arr2 = Array[U8]
    Endian.write_u16_be(0x1234, arr2)
    Endian.write_u32_be(0x12345678, arr2)
    Endian.write_u64_be(0x1122334455667788, arr2)
    Endian.write_u128_be(0x11223344556677889900AABBCCDDEEFF, arr2)
    
    try
      h.assert_eq[U16](0x1234, Endian.read_u16_be(arr2, 0)?)
      h.assert_eq[U32](0x12345678, Endian.read_u32_be(arr2, 2)?)
      h.assert_eq[U64](0x1122334455667788, Endian.read_u64_be(arr2, 6)?)
      h.assert_eq[U128](0x11223344556677889900AABBCCDDEEFF, Endian.read_u128_be(arr2, 14)?)
    else
      h.fail("Endian read failed")
    end

    h.assert_true(Endian.is_little_endian() or Endian.is_big_endian())
    if Endian.is_little_endian() then
      h.assert_false(Endian.is_big_endian())
    else
      h.assert_false(Endian.is_little_endian())
    end


class iso _TestRoaring32Empty is UnitTest
  fun name(): String => "roaring/32/Empty"


  fun apply(h: TestHelper) =>
    let bs = BitSet.create()
    let data = Roaring32Serializer.to_bytes(bs)
    h.assert_eq[USize](8, data.size())
    
    try
      let bs2 = Roaring32Serializer.from_bytes(data)?
      h.assert_true(bs2.is_empty())
    else
      h.fail("Roaring32 roundtrip failed")
    end


class iso _TestRoaring32Sparse is UnitTest
  fun name(): String => "roaring/32/Sparse"


  fun apply(h: TestHelper) =>
    let bs = BitSet.create()
    bs.set(10)
    bs.set(1000)
    bs.set(70000) // Different container, still < 2^32
    
    let data = Roaring32Serializer.to_bytes(bs)
    try
      let bs2 = Roaring32Serializer.from_bytes(data)?
      h.assert_eq[USize](3, bs2.cardinality())
      h.assert_true(bs2(10))
      h.assert_true(bs2(1000))
      h.assert_true(bs2(70000))
      h.assert_false(bs2(11))
    else
      h.fail("Roaring32 roundtrip failed")
    end


class iso _TestRoaring32Dense is UnitTest
  fun name(): String => "roaring/32/Dense"


  fun apply(h: TestHelper) =>
    let bs = BitSet.create()
    // Force a _BitRange (Bitmap container)
    // bitrange_min_capacity is 4096
    for i in Range(0, 5000) do
      bs.set(i)
    end
    
    let data = Roaring32Serializer.to_bytes(bs)
    try
      let bs2 = Roaring32Serializer.from_bytes(data)?
      h.assert_eq[USize](5000, bs2.cardinality())
      for i in Range(0, 5000) do
        h.assert_true(bs2(i))
      end
      h.assert_false(bs2(5000))
    else
      h.fail("Roaring32 roundtrip failed")
    end


class iso _TestRoaring32RLE is UnitTest
  fun name(): String => "roaring/32/RLE"


  fun apply(h: TestHelper) =>
    let bs = BitSet.create()
    // Force RLE
    bs.set_range(100, 1000)
    bs.set_range(2000, 3000)
    
    let data = Roaring32Serializer.to_bytes(bs)
    try
      let bs2 = Roaring32Serializer.from_bytes(data)?
      h.assert_eq[USize](1900, bs2.cardinality())
      h.assert_true(bs2(100))
      h.assert_true(bs2(999))
      h.assert_false(bs2(1000))
      h.assert_true(bs2(2000))
      h.assert_true(bs2(2999))
      h.assert_false(bs2(3000))
    else
      h.fail("Roaring32 roundtrip failed")
    end


class iso _TestRoaring64 is UnitTest
  fun name(): String => "roaring/64/Roundtrip"


  fun apply(h: TestHelper) =>
    let bs = BitSet.create()
    bs.set(10)
    bs.set(1234567890123) // High index
    
    let data = Roaring64Serializer.to_bytes(bs)
    try
      let bs2 = Roaring64Serializer.from_bytes(data)?
      h.assert_eq[USize](2, bs2.cardinality())
      h.assert_true(bs2(10))
      h.assert_true(bs2(1234567890123))
      h.assert_false(bs2(11))
    else
      h.fail("Roaring64 roundtrip failed")
    end


class iso _TestRoaringAutoDetect is UnitTest
  fun name(): String => "roaring/AutoDetect"


  fun apply(h: TestHelper) =>
    // 1. Test 32-bit detection
    let bs32 = BitSet.create()
    bs32.set(100)
    let data32 = RoaringSerializer.to_bytes(bs32)
    // Should be 32-bit format (starts with 0x303A)
    try
      h.assert_eq[U16](0x303A, Endian.read_u16_le(data32, 0)?)
      let bs32_back = RoaringSerializer.from_bytes(data32)?
      h.assert_true(bs32_back(100))
      h.assert_eq[USize](1, bs32_back.cardinality())
    else
      h.fail("32-bit auto-detect failed")
    end

    // 2. Test 64-bit detection
    let bs64 = BitSet.create()
    bs64.set(0x100000000) // 2^32
    let data64 = RoaringSerializer.to_bytes(bs64)
    // Should be 64-bit format (starts with chunk count = 1)
    try
      h.assert_eq[U64](1, Endian.read_u64_le(data64, 0)?)
      let bs64_back = RoaringSerializer.from_bytes(data64)?
      h.assert_true(bs64_back(0x100000000))
      h.assert_eq[USize](1, bs64_back.cardinality())
    else
      h.fail("64-bit auto-detect failed")
    end
