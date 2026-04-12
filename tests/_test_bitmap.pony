// Tests for `BitMap` implementation.


use "pony_test"
use "random"
use "time"
use "collections"
use "format"

use "../bitsx"


primitive BitMapTests
  fun tests(test: PonyTest) =>
    """
    The list of tests on `BitMap`.
    """
    test(_TestOne)
    test(_TestCreation)
    test(_TestMisc)
    test(_TestString)
    test(_TestConversion)
    test(_TestRandomAccess)
    test(_TestSetRange)
    test(_TestUnsetRange)
    test(_TestFlipRange)
    test(_TestGetRange)
    test(_TestIntersection)
    test(_TestUnion)
    test(_TestDifference)
    test(_TestExclusion)
    test(_TestInclusion)
    test(_TestIntersect)
    test(_TestIterators)
    test(_TestIteratorsWithShift)
    test(_TestKeysIteration)
    test(_TestValuesIteration)
    test(_TestUnsetKeys)
    test(_TestMinIndexEdge)
    test(_TestAlgebra)
    test(_TestMin)
    test(_TestNotOp)
    test(_TestHexDump)
    test(_TestConversionWithShift)
    test(_TestInplaceSetOps)
    test(_TestCompactFull)
    test(_TestApplyOutOfBounds)
    test(_TestFromStringEdge)
    test(_TestFormat)


class iso _TestOne is UnitTest
  """
  TODO: For debugging a single test
  """
  fun name(): String =>
    "bits/bitmap/TODO: For debugging a single test"

  fun apply(h: TestHelper) =>
    h.log("Single BitMap Test")

    let subs41 = BitMap
    let max: USize = 256
    subs41.set_range_in_place(0, max)
    h.assert_true(subs41.cardinality() == max)
    let max41 = try subs41.max()? else 0 end
    h.assert_true(max41 == (max - 1))
    h.log("subs41=" + subs41.formatted_string())
    let a: USize = 1
    let b: USize = 64
    let subs' = subs41.get_range(a, b)
    h.log(subs'.formatted_string())
    h.log("a=" + a.string() + ", b=" + b.string() + ", card=" + subs'.cardinality().string())
    h.assert_true(subs'.cardinality() == (b - a), "a/b")

    let a': USize = 0
    let b': USize = 128
    let subs'' = subs41.get_range(a', b')
    h.log(subs''.formatted_string())
    h.log("a=" + a'.string() + ", b=" + b'.string() + ", card=" + subs''.cardinality().string())
    h.assert_true(subs''.cardinality() == (b' - a'), "a/b")



class iso _TestCreation is UnitTest
  """
  Create various bitmaps.
  """
  fun name(): String =>
    "bits/bitmap/BitMap constructors"

  fun apply(h: TestHelper) =>
    var bs: BitMap = BitMap
    h.log("Create default BitMap")
    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == 64)

    h.log("Create empty BitMap")
    bs = BitMap(0, 0)
    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == 0)
    bs = BitMap(100, 100)
    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == 0)

    let capacity = U16(0).max_value().usize()
    h.log("Create large BitMap (" + capacity.string() + ")")
    bs = BitMap(0, capacity)
    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == capacity)

    h.log("Create empty BitMap from string")
    h.assert_no_error({() ? => BitMap.from_string("0b")?.is_empty()})

    h.log("Create from string with upper case binary prefix")
    h.assert_no_error({() ? => BitMap.from_string("0B0101")?.string() == "0b0101"})

    h.log("Creation from string without binary prefix")
    h.assert_error({() ? => BitMap.from_string("101010")?})

    h.log("Create from string with invalid string")
    h.assert_error({() ? => BitMap.from_string("1")?})

    let s = "0b_11111111_00000000_11111111_00000000"
    h.log("Create from string 32 bits with separators")
    bs = try BitMap.from_string(s)? else BitMap end
    h.assert_false(bs.is_empty())

    h.log("Create from string 32 bits without separators")
    bs = try BitMap.from_string("0b11111111000000001111111100000000")? else BitMap end
    h.assert_false(bs.is_empty())

    h.log("Create BitMap with inverted bounds (high < low)")
    bs = BitMap(100, 50)
    // Constructor corrects high to max(high, low), yielding an empty bitmap
    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == 0)
    // The bitmap should still be usable
    bs.set(200)
    h.assert_false(bs.is_empty())
    h.assert_true(bs(200))


class iso _TestMisc is UnitTest
  """
  Miscellaneous functions.

  TODO: COMPLETE TESTS
  """
  fun name(): String =>
    "bits/bitmap/Miscellaneous functions"

  fun apply(h: TestHelper) =>
    let rand = Rand
    let r1 = rand.u16().usize()
    let r2 = rand.u16().usize()
    let low = r1.min(r2)
    let high = r1.max(r2) + 1  // +1 so low < high always
    let capacity = high - low
    h.log("Compact large (" + capacity.string() + ") empty open BitMap on interval [" +
          low.string() + ", " + high.string() + ")")
    let bs = BitMap(low, high)

    h.log("BitMap is empty")
    h.assert_true(bs.is_empty())

    h.log("Size is " + capacity.string())
    h.log("bs.size() = " + bs.size().string())
    h.assert_true(bs.size() == capacity)

    h.log("Release memory with compact")
    bs.compact()
    h.log("bs.size = " + bs.size().string())
    h.assert_true(bs.size() == 0)

    h.log("Empty string")
    // Previously compacted for minimal string: Empty set
    h.assert_true(bs.string() == "0b")

    h.log("Clone empty BitMap")
    let bs_empty = bs.clone()
    h.assert_true(bs_empty == bs)

    h.log("Clone small BitMap")
    let bs1 = try BitMap.from_string("0b_10001101")? else BitMap end
    let cbs1 = bs1.clone()
    h.assert_true(cbs1 == bs1)

    h.log("Clone large random BitMap")
    let rbs: BitMap = (
      let set_bits = rand.u16().usize() + 23456
      let tbs = BitMap
      h.log("Generating random BitMap with " + set_bits.string() + " bit sets")
      for i in Range(0, set_bits) do
        let index = rand.u16().usize()
        tbs.set(index)
      end
      tbs
    )
    let twin = rbs.clone()
    h.assert_true(rbs == twin)
    h.log("Flip one bit so the BitMap are no more equal")
    let index = rand.u16().usize()
    rbs.flip(index)
    h.assert_false(rbs == twin)

    // Check that test bit set is not empty (it could happen...)
    h.assert_false(rbs.is_empty())


class iso _TestString is UnitTest
  """
  String representations.
  """
  fun name(): String =>
    "bits/bitmap/String representations"

  fun apply(h: TestHelper) =>
    let s = "0b_01000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let bs = try
      BitMap.from_string(s) ?
    else
      BitMap
    end

    h.assert_false(bs.is_empty())

    // string() outputs exactly _high bits (72 here), so the round-trip is idempotent.
    let s_default = "0b010001111001010010010010001000010111010110101010010001001000100011111001"
    h.log("String representation")
    h.log("bs = " + bs.string())
    h.assert_true(bs.string() == s_default)

    // Variations
    let s_short_nosep_nopref = "010001111001010010010010001000010111010110101010010001001000100011111001"
    let s_short_nosep_pref = "0b010001111001010010010010001000010111010110101010010001001000100011111001"
    let s_short_sep_nopref = "01000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_short_sep_pref = "0b_01000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_long_nosep_nopref = "00000000000000000000000000000000000000000000000000000000010001111001010010010010001000010111010110101010010001001000100011111001"
    let s_long_nosep_pref = "0b00000000000000000000000000000000000000000000000000000000010001111001010010010010001000010111010110101010010001001000100011111001"
    let s_long_sep_nopref = "00000000_00000000_00000000_00000000_00000000_00000000_00000000_01000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_long_sep_pref = "0b_00000000_00000000_00000000_00000000_00000000_00000000_00000000_01000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"

    h.log("Short representation without separator and prefix")
    h.log(bs.formatted_string(where short = true, separator = false, prefix = false))
    h.assert_true(bs.formatted_string(where short = true, separator = false, prefix = false) == s_short_nosep_nopref)

    h.log("Short representation without separator but prefix")
    h.log(bs.formatted_string(where short = true, separator = false, prefix = true))
    h.assert_true(bs.formatted_string(where short = true, separator = false, prefix = true) == s_short_nosep_pref)
    
    h.log("Short representation with separator and no prefix")
    h.log(bs.formatted_string(where short = true, separator = true, prefix = false))
    h.assert_true(bs.formatted_string(where short = true, separator = true, prefix = false) == s_short_sep_nopref)

    h.log("Short representation with separator and prefix")
    h.log(bs.formatted_string(where short = true, separator = true, prefix = true))
    h.assert_true(bs.formatted_string(where short = true, separator = true, prefix = true) == s_short_sep_pref)
    
    h.log("Long representation without separator and prefix")
    h.log(bs.formatted_string(where short = false, separator = false, prefix = false))
    h.assert_true(bs.formatted_string(where short = false, separator = false, prefix = false) == s_long_nosep_nopref)

    h.log("Long representation without separator but prefix")
    h.log(bs.formatted_string(where short = false, separator = false, prefix = true))
    h.assert_true(bs.formatted_string(where short = false, separator = false, prefix = true) == s_long_nosep_pref)
    
    h.log("Long representation with separator and no prefix")
    h.log(bs.formatted_string(where short = false, separator = true, prefix = false))
    h.assert_true(bs.formatted_string(where short = false, separator = true, prefix = false) == s_long_sep_nopref)

    h.log("Long representation with separator and prefix")
    h.log(bs.formatted_string(where short = false, separator = true, prefix = true))
    h.assert_true(bs.formatted_string(where short = false, separator = true, prefix = true) == s_long_sep_pref)
    
    // Let's try with a large random bitmap
    let rbs = (
      let rand = Rand
      let set_bits = rand.u16().usize() + 12345
      let tbs = BitMap
      h.log("Generating random BitMap with " + set_bits.string() + " bit sets")
      for i in Range(0, set_bits) do
        let index = rand.u16().usize()
        tbs.set(index)
      end
      tbs
    )

    // Check that test bit sets are not empty
    h.assert_false(rbs.is_empty())

    h.log("Random bitmap has capacity " + rbs.size().string())
    h.log("Highest bit in random bitmap is " + try rbs.max()?.string() else "UNKNOWN" end)
    h.log("Random rbs = " + rbs.string())

    // string() is idempotent: parsing its output and re-stringifying gives the same result.
    h.assert_true(try BitMap.from_string(rbs.string())?.string() else "" end == rbs.string())


class iso _TestConversion is UnitTest
  """
  Numeric conversions.
  """
  fun name(): String =>
    "bits/bitmap/Numeric conversions"

  fun apply(h: TestHelper) =>
    //                   0x       81      Add some leading bits to test get_range()
    let s: String = "0b_10000001" +
    //                            20       2B       9D       7A       9E       2F       E7       2A
                          "_00100000_00101011_10011101_01111010_10011110_00101111_11100111_00101010" +
    //                            BF       66       5E       25       81       0B       8D       79
                          "_10111111_01100110_01011110_00100101_10000001_00001011_10001101_01111001"
    let bs = try
      BitMap.from_string(s) ?
    else
      BitMap
    end

    h.log("To U8")
    let bs1 = bs.get_range(0, U8(0).bitwidth().usize())
    h.log("bs.u8 = " + Format.int[U8](bs.u8(), FormatHex))
    h.log("bs1.u8 = " + Format.int[U8](bs1.u8(), FormatHex))
    h.assert_true(bs.u8() == U8(0x79))
    h.assert_true(bs1.u8() == bs.u8())

    h.log("To I8")
    h.log("bs.i8 = " + Format.int[I8](bs.i8(), FormatHex))
    h.assert_true(bs.i8() == U8(0x79).i8())
    h.assert_true(bs1.i8() == bs.i8())

    h.log("To U16")
    let bs2 = bs.get_range(0, U16(0).bitwidth().usize())
    h.log("bs.u16 = " + Format.int[U16](bs.u16(), FormatHex))
    h.assert_true(bs.u16() == U16(0x8D79))
    h.assert_true(bs2.u16() == bs.u16())

    h.log("To I16")
    h.log("bs.i16 = " + Format.int[I16](bs.i16(), FormatHex))
    h.assert_true(bs.i16() == U16(0x8D79).i16())
    h.assert_true(bs2.i16() == bs.i16())

    h.log("To U32")
    let bs3 = bs.get_range(0, U32(0).bitwidth().usize())
    h.log("bs.u32 = " + Format.int[U32](bs.u32(), FormatHex))
    h.assert_true(bs.u32() == U32(0x810B8D79))
    h.assert_true(bs3.u32() == bs.u32())

    h.log("To I32")
    h.log("bs.i32 = " + Format.int[I32](bs.i32(), FormatHex))
    h.assert_true(bs.i32() == U32(0x810B8D79).i32())
    h.assert_true(bs3.i32() == bs.i32())

    h.log("To U64")
    let bs4 = bs.get_range(0, U64(0).bitwidth().usize())
    h.log("bs.u64 = " + Format.int[U64](bs.u64(), FormatHex))
    h.assert_true(bs.u64() == U64(0xBF665E25810B8D79))
    h.assert_true(bs4.u64() == bs.u64())

    h.log("To I64")
    h.log("bs.i64 = " + Format.int[I64](bs.i64(), FormatHex))
    h.assert_true(bs.i64() == U64(0xBF665E25810B8D79).i64())
    h.assert_true(bs4.i64() == bs.i64())

    h.log("To U128")
    let bs5 = bs.get_range(0, U128(0).bitwidth().usize())
    h.log("bs.u128 = " + Format.int[U128](bs.u128(), FormatHex))
    h.assert_true(bs.u128() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79))
    h.assert_true(bs5.u128() == bs.u128())
//TODO
    h.log("bs5 = " + bs5.formatted_string())
    h.log("bs = " + bs.formatted_string())

    h.log("To I128")
    h.log("bs.i128 = " + Format.int[I128](bs.i128(), FormatHex))
    h.assert_true(bs.i128() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).i128())
    h.assert_true(bs5.i128() == bs.i128())

    h.log("To USize")
    let bs6 = bs.get_range(0, USize(0).bitwidth().usize())
    h.log("bs.usize = " + Format.int[USize](bs.usize(), FormatHex))
    h.assert_true(bs.usize() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).usize())
    h.assert_true(bs6.usize() == bs.usize())

    h.log("To ISize")
    h.log("bs.isize = " + Format.int[ISize](bs.isize(), FormatHex))
    h.assert_true(bs.isize() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).isize())
    h.assert_true(bs6.isize() == bs.isize())

    h.log("To ULong")
    let bs7 = bs.get_range(0, ULong(0).bitwidth().usize())
    h.log("bs.ulong = " + Format.int[ULong](bs.ulong(), FormatHex))
    h.assert_true(bs.ulong() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).ulong())
    h.assert_true(bs7.ulong() == bs.ulong())

    h.log("To ILong")
    h.log("bs.ilong = " + Format.int[ILong](bs.ilong(), FormatHex))
    h.assert_true(bs.ilong() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).ilong())
    h.assert_true(bs7.ilong() == bs7.ilong())


class iso _TestRandomAccess is UnitTest
  """
  Access and change individual bits.
  """
  fun name(): String =>
    "bits/bitmap/Access and change individual bits"

  fun apply(h: TestHelper) =>
    h.log("Access and change individual bits")
    let s1 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s2 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Set 130 random bits over 117")
    let sbs01 = BitMap
    let rand1 = Rand(1)  // We always want the same result
    for i in Range(0, 130) do
      let index = rand1.usize() % 117
      sbs01.set(index)
    end
    h.log("sbs01 = " + sbs01.formatted_string())
    h.assert_true(sbs01.cardinality() == 80)

    h.log("Update 130 random bits over 117")
    let sbs02 = BitMap
    let rand2 = Rand(1)  // We always want the same result
    for i in Range(0, 130) do
      let index = rand2.usize() % 117
      sbs02(index) = true
    end
    h.log("sbs02 = " + sbs02.formatted_string())
    h.assert_true(sbs02.cardinality() == 80)
    h.assert_true(sbs01 == sbs02)

    h.log("Apply all bits individually")
    for i in Range(0, sbs01.size()) do
      h.assert_true(sbs01(i) == sbs02(i))
    end

    h.log("Random update and apply")
    let sbs03 = BitMap
    let rand3 = Rand(1)
    for i in Range(0, 450) do
      // Don't go with Range over 450 if you don't trust the random generator!
      let index = rand3.usize() % 99_983
      let old_value = sbs03(index) = true
      let new_value = sbs03(index)
      // There's a very small chance that that bit was already set...
      h.assert_false(old_value, "index = " + index.string())
      h.assert_true(new_value)
      h.assert_true(sbs03(index))
    end

    h.log("Set all bits individually")
    let sbs11 = bs1.clone()
    let max_bs1 = try bs1.max()? else 0 end
    for i in Range(0, max_bs1) do
      sbs11.set(i)
    end
    h.assert_true(sbs11 == bs2)

    h.log("s2 -> s1 with update")
    let sbs21 = bs2.clone()
    let max_bs2 = try bs2.max()? else 0 end
    for i in Range(max_bs2 - 1, -1, -1) do
      sbs21(i) = false
    end
    h.log("sbs21 = " + sbs21.formatted_string())
    h.assert_true(sbs21 == bs1)

    h.log("Check sbs21 === bs1 with apply")
    for i in Range(0, sbs21.size()) do
      h.assert_true(sbs21(i) == bs1(i))
    end

    h.log("Unset 234 random bits over 257")
    let sbs22 = bs0.clone()
    let rand4 = Rand(1) // Always same random numbers
    sbs22.set_range_in_place(0, 257)
    h.log("sbs22 = " + sbs22.formatted_string())
    for i in Range(0, 257) do
      let index = rand4.usize() % 257
      sbs22.unset(index)
    end
    h.log("sbs22 = " + sbs22.formatted_string())
    h.assert_true(sbs22.cardinality() == 91)

    h.log("Flip individual bits")
    let sbs31 = bs3.clone()
    let max_bs3 = try bs3.max()? else 0 end
    h.log("bs3   = " + bs3.formatted_string())
    for i in Range(0, max_bs3 + 1) do
      sbs31.flip(i)
    end
    let max_sbs31 = try sbs31.max()? else 0 end
    h.log("sbs31 = " + sbs31.formatted_string())
    for i in Range(max_bs3, -1, -1) do
      sbs31.flip(i)
    end
    h.log("sbs31 = " + sbs31.formatted_string())
    h.assert_true(sbs31 == bs3)
    h.assert_true(max_sbs31 == (max_bs3 - 8))

    h.log("Moving set/unset/flip bits")
    let bs4 = BitMap(0)
    for i in Range(0, 1024) do
      bs4(i) = true
      h.assert_true(bs4.cardinality() == (i + 1))
      bs4.flip(i)
      h.assert_true(bs4.cardinality() == i)
      bs4.set(i)
      h.assert_true(bs4.cardinality() == (i + 1))
      bs4.unset(i)
      h.assert_true(bs4.cardinality() == i)
      bs4.flip(i)
    end


class iso _TestSetRange is UnitTest
  """
  Set range. Test at the same time `set_range_in_place` as called by `set_range`.
  """
  fun name(): String =>
    "bits/bitmap/Set range"

  fun apply(h: TestHelper) =>
    h.log("Set range")
    let s1 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s2 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end
    
    h.log("bs0    = " + bs0.formatted_string())
    h.log("1 bit: [3, 4)")
    let setr01 = bs0.set_range(3, 4)
    h.log("setr01 = " + setr01.formatted_string())
    h.assert_true(setr01.formatted_string() == "0b_00001000")

    h.log("2 bits with 0: [0, 2)")
    let setr02 = bs0.set_range(0, 2)
    h.log("setr02 = " + setr02.formatted_string())
    h.assert_true(setr02.formatted_string() == "0b_00000011")

    h.log("3 bits: [4, 7)")
    let setr03 = bs0.set_range(4, 7)
    h.log("setr03 = " + setr03.formatted_string())
    h.assert_true(setr03.formatted_string() == "0b_01110000")

    h.log("10 bits cross byte: [5, 15)")
    let setr04 = bs0.set_range(5, 15)
    h.log("setr04 = " + setr04.formatted_string())
    h.assert_true(setr04.formatted_string() == "0b_01111111_11100000")

    h.log("bs1    = " + bs1.formatted_string())
    h.log("1 bit: [5, 6)")
    let setr11 = bs1.set_range(5, 6)
    h.log("setr11 = " + setr11.formatted_string())
    h.assert_true(setr11.formatted_string() == "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00100000")

    h.log("From 0 range: [0, 8)")
    let setr12 = bs1.set_range(0, 8)
    h.log("setr12 = " + setr12.formatted_string())
    h.assert_true(setr12.formatted_string() == "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_11111111")

    h.log("Low > high: [42, 26)")
    let setr13 = bs1.set_range(42, 26)
    h.log("setr13 = " + setr13.formatted_string())
    h.assert_true(setr13 == bs1)  // Nothing is done if `to > from`.
    h.assert_true(setr13.formatted_string() == "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")

    h.log("Low > max: [100, 110)")
    let setr14 = bs1.set_range(100, 110)
    h.log("setr14 = " + setr14.formatted_string())
    h.assert_true(setr14.formatted_string() == "0b_00111111_11110000_00000000_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")

    h.log("Cross 2 array items: [60, 90)")
    let setr15 = bs1.set_range(60, 90)
    h.log("setr15 = " + setr15.formatted_string())
    h.assert_true(setr15.formatted_string() == "0b_00000011_11111111_11111111_11111111_11110000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
    h.assert_true(try setr15.max()? else 0 end == 89)
    h.assert_true(setr15.cardinality() == 30)

    h.log("Cross 3 array items; [70, 150)")
    let setr16 = bs1.set_range(70, 150)
    h.log("setr16 = " + setr16.formatted_string())
    h.assert_true(setr16.formatted_string() == "0b_00111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
    h.assert_true(try setr16.max()? else 0 end == 149)
    h.assert_true(setr16.cardinality() == 80)

    h.log("Doesn't change set bits")
    let setr21 = bs2.set_range(20, 40)
    h.log("setr21 = " + setr21.formatted_string())
    h.assert_true(setr21 == bs2)

    h.log("Does change bits")
    let setr31 = bs3.set_range(60, 100)
    h.log("setr31 = " + setr31.formatted_string())
    h.assert_false(setr31 == bs3)
    h.assert_true(setr31.cardinality() >= (100 - 60))
    h.assert_true(try setr31.max()? else 0 end >= (100 - 1))

    h.log("Moving set_range")
    let bs4 = BitMap(512, 1024)
    for from in Range(512, 1024) do
      for to in Range(512, 1024) do
        bs4.set_range_in_place(from, to)
        h.assert_true(bs4.cardinality() == if from >= to then 0 else to - from end)
        bs4.clear()
      end
    end


class iso _TestUnsetRange is UnitTest
  """
  Unset range. Test at the same time `unset_range_in_place` as called by `unset_range`.
  """
  fun name(): String =>
    "bits/bitmap/Unset range"

  fun apply(h: TestHelper) =>
    h.log("Unset range")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end
    
    h.log("bs0    = " + bs0.formatted_string())
    h.log("1 bit does not change empty set: [3, 4)")
    let usetr01 = bs0.unset_range(3, 4)
    h.log("usetr01 = " + usetr01.formatted_string())
    h.assert_true(usetr01 == bs0)

    h.log("2 bits with 0 do not change empty set: [0, 2)")
    let usetr02 = bs0.unset_range(0, 2)
    h.log("usetr02 = " + usetr02.formatted_string())
    h.assert_true(usetr02 == bs0)

    h.log("3 bits do not change empty set: [4, 7)")
    let usetr03 = bs0.unset_range(4, 7)
    h.log("usetr03 = " + usetr03.formatted_string())
    h.assert_true(usetr03 == bs0)

    h.log("10 bits cross byte do not change empty set: [5, 15)")
    let usetr04 = bs0.unset_range(5, 15)
    h.log("usetr04 = " + usetr04.formatted_string())
    h.assert_true(usetr04 == bs0)

    h.log("bs1     = " + bs1.formatted_string())
    h.log("1 bit: [5, 6)")
    let usetr11 = bs1.unset_range(5, 6)
    h.log("usetr11 = " + usetr11.formatted_string())
    h.assert_true(usetr11.formatted_string() == "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11011111")

    h.log("From 0 range: [0, 8)")
    let usetr12 = bs1.unset_range(0, 8)
    h.log("usetr12 = " + usetr12.formatted_string())
    h.assert_true(usetr12.formatted_string() == "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_00000000")

    h.log("Low > high: [42, 26)")
    let usetr13 = bs1.unset_range(42, 26)
    h.log("usetr13 = " + usetr13.formatted_string())
    h.assert_true(usetr13 == bs1)  // Nothing is done if `to > from`.
    h.assert_true(usetr13.formatted_string() == "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")

    h.log("Low > max does not change bitmap: [100, 110)")
    let usetr14 = bs1.unset_range(100, 110)
    h.log("usetr14 = " + usetr14.formatted_string())
    h.assert_true(usetr14 == bs1)
    h.assert_true(usetr14.formatted_string() == "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")

    h.log("High > max shorten bitmap: [60, 110)")
    let usetr15 = bs1.unset_range(60, 110)
    h.log("usetr15 = " + usetr15.formatted_string())
    h.assert_false(usetr15 == bs1)
    h.assert_true(usetr15.formatted_string() == "0b_00001111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")

    h.log("Cross 2 array items: [60, 90)")
    let usetr16 = bs1.unset_range(60, 90)
    h.log("usetr16 = " + usetr16.formatted_string())
    h.assert_true(usetr16.formatted_string() == "0b_00001111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")
    h.assert_true(usetr16 == usetr15)
    h.assert_true(try usetr16.max()? else 0 end == 59)
    h.assert_true(usetr16.cardinality() == 60)

    h.log("Cross 3 array items; [70, 150)")
    let usetr17 = bs1.unset_range(70, 150)
    h.log("usetr17 = " + usetr17.formatted_string())
    h.assert_true(usetr17.formatted_string() == "0b_00111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")
    h.assert_true(try usetr17.max()? else 0 end == 69)
    h.assert_true(usetr17.cardinality() == 70)

    h.log("Doesn't change unset bits")
    let usetr21 = bs2.unset_range(20, 40)
    h.log("usetr21 = " + usetr21.formatted_string())
    h.assert_true(usetr21 == bs2)

    h.log("Does change bits")
    let usetr31 = bs3.unset_range(60, 100)
    h.log("usetr31 = " + usetr31.formatted_string())
    h.assert_false(usetr31 == bs3)
    h.assert_true(usetr31.cardinality() <= ((try bs3.max()? else 0 end) - (100 - 60)))
    h.assert_true(try usetr31.max()? else 0 end <= try bs3.max()? else 0 end)
    
    h.log("Moving unset_range")
    let bs4 = BitMap(256, 768)
    bs4.set_range_in_place(256, 768)
    for from in Range(256, 768) do
      for to in Range(256, 768) do
        bs4.unset_range_in_place(from, to)
        h.assert_true(bs4.cardinality() == if from >= to then 512 else 512 - (to - from) end)
        bs4.set_range_in_place(256, 768)
      end
    end


class iso _TestFlipRange is UnitTest
  """
  Flip range. Test at the same time `flip_range_in_place` as called by `flip_range`.
  """
  fun name(): String =>
    "bits/bitmap/Flip range"

  fun apply(h: TestHelper) =>
    h.log("Flip")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Double flip = idempotent: [10, 40), [30, 50), [60, 120), [260, 300)")
    let fbs01 = bs0.flip_range(10, 40).flip_range(10, 40)
    let fbs11 = bs1.flip_range(30, 50).flip_range(30, 50)
    let fbs21 = bs2.flip_range(60, 120).flip_range(60, 120)
    let fbs31 = bs3.flip_range(260, 300).flip_range(260, 300)
    h.assert_true(fbs01 == bs0)
    h.assert_true(fbs11 == bs1)
    h.assert_true(fbs21 == bs2)
    h.assert_true(fbs31 == bs3)

    h.log("From empty set from 0: [0, 20)")
    h.log("bs0    = " + bs0.formatted_string())
    let fbs02 = bs0.flip_range(0, 20)
    h.log("fbs02 = " + fbs02.formatted_string())
    h.assert_true(fbs02.formatted_string() == "0b_00001111_11111111_11111111")
    h.assert_true(try fbs02.max()? else 0 end == 19)
    h.assert_true(fbs02.cardinality() == 20)

    h.log("From empty set from 10: [10, 20)")
    let fbs03 = bs0.flip_range(10, 20)
    h.log("fbs03 = " + fbs03.formatted_string())
    h.assert_true(fbs03.formatted_string() == "0b_00001111_11111100_00000000")
    h.assert_true(try fbs02.max()? else 0 end == 19)
    h.assert_true(fbs03.cardinality() == 10)

    h.log("Low > high: [20, 10)")
    let fbs04 = bs0.flip_range(20, 10)
    h.log("fbs04 = " + fbs04.formatted_string())
    h.assert_true(fbs04 == bs0)

    h.log("bs2 -> bs1: [0, 87)")
    let fbs22 = bs2.flip_range(0, 87)
    h.log("fbs22 = " + fbs22.formatted_string())
    h.assert_true(fbs22 == bs1)

    h.log("bs1 -> bs2: [0, 87)")
    let fbs12 = bs1.flip_range(0, 87)
    h.log("fbs12 = " + fbs12.formatted_string())
    h.assert_true(fbs12 == bs2)

    h.log("bs1 -> bs3: extend + [8, 16), [24, 32), [40. 48), etc.")
    let bs3_max = try bs3.max()? else 0 end
    let fbs13 = bs1.clone()
    fbs13.set_range_in_place(0, bs3_max + 1)
    for i in Range(0, bs3_max / 8) do
      if (i % 2) == 1 then
        fbs13.flip_range_in_place(i * 8, (i + 1) * 8)
      end
    end
    h.log("fbs13 = " + fbs13.formatted_string())
    h.assert_true(fbs13 == bs3)

    h.log("Moving flip_range")
    let bs4 = BitMap
    for from in Range(0, 512) do
      for to in Range(0, 512) do
        bs4.flip_range_in_place(from, to)
        h.assert_true(bs4.cardinality() == if from >= to then 0 else to - from end)
        bs4.flip_range_in_place(from, to)
      end
    end


class iso _TestGetRange is UnitTest
  """
  Get ranges.
  """
  fun name(): String =>
    "bits/bitmap/Get ranges"

  fun apply(h: TestHelper) =>
    h.log("Get ranges")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Subset from empty set is empty: [10, 20)")
    h.log("bs0    = " + bs0.formatted_string())
    let subs01 = bs0.get_range(10, 20)
    h.log("subs01 = " + subs01.formatted_string())
    h.assert_true(subs01 == bs0)

    h.log("From 0 range: [0, 8)")
    h.log("bs1    = " + bs1.formatted_string())
    let subs11 = bs1.get_range(0, 8)
    h.log("subs11 = " + subs11.formatted_string())
    h.assert_true(subs11.formatted_string() == "0b_11111111")

    h.log("1 bit: [17, 18)")
    let subs12 = bs1.get_range(17, 18)
    h.log("subs12 = " + subs12.formatted_string())
    h.assert_true(subs12.formatted_string() == "0b_00000010_00000000_00000000")

    h.log("Low > high: [42, 26)")
    let subs13 = bs1.get_range(42, 26)
    h.log("subs13 = " + subs13.formatted_string())
    h.assert_true(subs13.formatted_string() == "0b")

    h.log("Superset out of bounds Low > max: [500, 510)")
    let subs14 = bs1.get_range(500, 510)
    h.log("subs14 = " + subs14.formatted_string())
    h.assert_true(subs14.is_empty())
    h.assert_true(subs14.formatted_string() == "0b")

    h.log("Cross 2 array items (to < max): [60, 85)")
    let subs15 = bs1.get_range(60, 85)
    h.log("subs15 = " + subs15.formatted_string())
    h.assert_true(subs15.formatted_string() == "0b_00011111_11111111_11111111_11110000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
    h.assert_true(subs15.cardinality() == 25)

    h.log("Superset cross 2 array items (to > max): [60, 185)")
    let subs16 = bs1.get_range(60, 185)
    h.log("subs16 = " + subs16.formatted_string())
    h.assert_true(subs16.formatted_string() == "0b_11111111_11111111_11111111_11110000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
    h.assert_true(subs16.cardinality() == 28)

    h.log("Multiple subsets and supersets")
    let subs41 = bs0.clone()
    let max: USize = 256
    subs41.set_range_in_place(0, max)
    h.assert_true(subs41.cardinality() == max)
    let max41 = try subs41.max()? else 0 end
    h.assert_true(max41 == (max - 1))
    h.log("subs41=" + subs41.formatted_string())

    for i in Range(0, max) do
      for j in Range(i, max) do
        let subs = subs41.get_range(i, j)
        h.assert_true(subs.cardinality() == (j - i))
        h.log(subs.formatted_string())
        // TODO
        h.log("i=" + i.string() + ", j=" + j.string() + ", card=" + subs.cardinality().string())
      end
    end


class iso _TestIntersection is UnitTest
  """
  Intersection (boolean and). Test also `and_in_place`.
  """
  fun name(): String =>
    "bits/bitmap/Intersection (and)"

  fun apply(h: TestHelper) =>
    h.log("Insersection")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Empty set")
    h.assert_true((bs0 and bs0) == bs0)
    h.assert_true((bs0 and bs1) == bs0)
    h.assert_true((bs0 and bs2) == bs0)
    h.assert_true((bs3 and bs0) == bs0)

    h.log("Fixed sets")
    h.assert_true((bs1 and bs1) == bs1)
    h.assert_true((bs2 and bs2) == bs2)
    h.assert_true((bs3 and bs3) == bs3)
    h.assert_true((bs1 and bs3) == (bs3 and bs1))
    h.assert_true((bs1 and bs2) == (bs2 and bs1))
    h.assert_true((bs1 and bs2).cardinality() == 1)
    
    h.log("Random sets")
    let rand1 = Rand(1)  // We always want the same result
    for i in Range(0, 10) do
      let rbs1 = BitMap
      let rbs2 = BitMap
      for j in Range(0, 512) do
        rbs1(j) = (rand1.usize() % 2) == 0
        rbs2(j) = (rand1.usize() % 2) == 0
      end
      h.assert_true((rbs1 and rbs2).cardinality() <= (rbs1.cardinality() + rbs2.cardinality()))
    end


class iso _TestUnion is UnitTest
  """
  Union (boolean or). Test also `or_in_place`.
  """
  fun name(): String =>
    "bits/bitmap/Union (or)"

  fun apply(h: TestHelper) =>
    h.log("Union")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Empty set")
    h.assert_true((bs0 or bs0) == bs0)
    h.assert_true((bs0 or bs1) == bs1)
    h.assert_true((bs0 or bs2) == bs2)
    h.assert_true((bs3 or bs0) == bs3)

    h.log("Fixed sets")
    h.assert_true((bs1 or bs1) == bs1)
    h.assert_true((bs2 or bs2) == bs2)
    h.assert_true((bs3 or bs3) == bs3)
    h.assert_true((bs1 or bs3) == (bs3 or bs1))
    h.assert_true((bs1 or bs2) == (bs2 or bs1))
    h.assert_true((bs1 or bs2).cardinality() == bs1.cardinality())
    
    h.log("Random sets")
    let rand1 = Rand(1)  // We always want the same result
    for i in Range(0, 10) do
      let rbs1 = BitMap
      let rbs2 = BitMap
      for j in Range(0, 512) do
        rbs1(j) = (rand1.usize() % 2) == 0
        rbs2(j) = (rand1.usize() % 2) == 0
      end
      h.assert_true((rbs1 or rbs2).cardinality() <= (rbs1.cardinality() + rbs2.cardinality()))
    end


class iso _TestDifference is UnitTest
  """
  Difference (boolean "and not"). Test also `and_not_in_place`.
  """
  fun name(): String =>
    "bits/bitmap/Difference (and not)"

  fun apply(h: TestHelper) =>
    h.log("Difference")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("And not")
    let rand1 = Rand(1)  // We always want the same result
    for i in Range(0, 10) do
      let rbs1 = BitMap
      let rbs2 = BitMap
      for j in Range(0, 512) do
        rbs1(j) = (rand1.usize() % 2) == 0
        rbs2(j) = (rand1.usize() % 2) == 0
      end
      h.assert_true(rbs1.and_not(rbs2) == (rbs1 and (rbs2.flip_range(0, 512))))
      h.assert_true(rbs2.and_not(rbs1) == (rbs2 and (rbs1.flip_range(0, 512))))
    end


class iso _TestExclusion is UnitTest
  """
  Exclusion (boolean xor). Test also `xor_in_place`.
  """
  fun name(): String =>
    "bits/bitmap/Exclusion (xor)"

  fun apply(h: TestHelper) =>
    h.log("Exclusion")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Exclude itself is empty set")
    h.assert_true((bs0 xor bs0) == bs0)
    h.assert_true((bs1 xor bs1) == bs0)
    h.assert_true((bs2 xor bs2) == bs0)
    h.assert_true((bs3 xor bs3) == bs0)


class iso _TestInclusion is UnitTest
  """
  Inclusion.
  """
  fun name(): String =>
    "bits/bitmap/Inclusion"

  fun apply(h: TestHelper) =>
    h.log("Inclusion")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Empty set is contained in any set")
    h.assert_true(bs0.contains(bs0))
    h.assert_true(bs1.contains(bs0))
    h.assert_true(bs2.contains(bs0))
    h.assert_true(bs3.contains(bs0))
    h.assert_false(bs0.contains(bs1))
    h.assert_false(bs0.contains(bs2))
    h.assert_false(bs0.contains(bs3))

    h.log("Inclusion")
    h.assert_true((bs3 or bs2.flip_range(0, 88)).contains(bs1))


class iso _TestIntersect is UnitTest
  """
  Intersect.
  """
  fun name(): String =>
    "bits/bitmap/Intersect"

  fun apply(h: TestHelper) =>
    h.log("Inntersect")
    let s1 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let s2 = "0b_10000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000"
    let s3 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end
    let bs3 = try BitMap.from_string(s3)? else BitMap end

    h.log("Empty set does not intersect any set")
    h.assert_false(bs0.intersects(bs0))
    h.assert_false(bs0.intersects(bs1))
    h.assert_false(bs0.intersects(bs2))
    h.assert_false(bs0.intersects(bs3))
    h.assert_false(bs0.intersects(bs0))
    h.assert_false(bs1.intersects(bs0))
    h.assert_false(bs2.intersects(bs0))
    h.assert_false(bs3.intersects(bs0))

    h.log("Common bits")
    h.assert_true(bs1.intersects(bs1))
    h.assert_true(bs1.intersects(bs2))
    h.assert_true(bs1.intersects(bs3))
    h.assert_true(bs2.intersects(bs1))
    h.assert_true(bs2.intersects(bs2))
    h.assert_true(bs2.intersects(bs3))
    h.assert_true(bs3.intersects(bs1))
    h.assert_true(bs3.intersects(bs2))
    h.assert_true(bs3.intersects(bs3))

    h.log("Disjoint sets")
    let bs4 = BitMap(0, 512).set_range(256, 512)
    h.assert_false(bs4.intersects(bs3))


class iso _TestIterators is UnitTest
  """
  Iterates over bitmaps.
  """
  fun name(): String =>
    "bits/bitmap/Iterators"

  fun apply(h: TestHelper) =>
    h.log("Iterators")
    let s1 = "0b_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000_11111111_00000000"
    let bs0 = BitMap(0, 0) // Empty bitmap
    let bs1 = try BitMap.from_string(s1)? else BitMap end

    h.log("Empty set")
    var counter: USize = 0
    for k in bs0.keys(where forward = true, tb = true) do
      counter = counter + 1
    end
    h.assert_true(counter == 0)
    for k in bs0.keys(where forward = false, tb = true) do
      counter = counter + 1
    end
    h.assert_true(counter == 0)
    for k in bs0.keys(where forward = true, tb = false) do
      counter = counter + 1
    end
    h.assert_true(counter == 0)
    for k in bs0.keys(where forward = true, tb = false) do
      counter = counter + 1
    end
    h.assert_true(counter == 0)

    h.log("Forward / Backward on keys")
    var size_counter: USize = 0
    for k in bs1.keys(where forward = true, tb = true) do
      counter = counter + 1
    end
    size_counter = size_counter + counter
    h.log("counter = " + counter.string())
    for k in bs1.keys(where forward = false, tb = true) do
      counter = counter - 1
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == 0)
    for k in bs1.keys(where forward = true, tb = false) do
      counter = counter + 1
    end
    size_counter = size_counter + counter
    h.log("counter = " + counter.string())
    for k in bs1.keys(where forward = false, tb = false) do
      counter = counter - 1
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == 0)
    h.assert_true(size_counter == bs1.size())

    h.log("Forward / Backward on values")
    counter = 0
    var s: String = ""  // Reconstruct the bitmap representation
    for v in bs1.values(where forward = true) do
      h.assert_true(v == (((counter / 8) % 2) == 1))
      if (counter % 8) == 0 then
        s = (if v then "1" else "0" end) + (if counter != 0 then "_" else "" end) + s
      else
        s = (if v then "1" else "0" end) + s
      end
      counter = counter + 1
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == (try bs1.max()? + 1 else 0 end))

    s = "0b_" + s
    h.assert_true(s == bs1.formatted_string())
    h.log("bs1 = " + bs1.formatted_string())
    h.log("s   = " + s)

    for v in bs1.values(where forward = false) do
      counter = counter - 1
      h.assert_true(v == (((counter / 8) % 2) == 1))
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == 0)

    s = ""
    h.assert_true(counter == 0)
    for v in bs1.values(where forward = true, leading_0 = true) do
      s = (if v then "1" else "0" end) + s
      counter = counter + 1
    end
    s = "0b" + s
    h.log("counter = " + counter.string())
    h.assert_true(s == bs1.formatted_string(where short = false, separator = false, prefix = true))
    h.log("bs1 = " + bs1.formatted_string(where short = false, separator = false, prefix = true))
    h.log("s   = " + s)

    for v in bs1.values(where forward = false, leading_0 = true) do
      counter = counter - 1
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == 0)


class iso _TestIteratorsWithShift is UnitTest
  """
  Iterates over shifted bitmaps.
  """
  fun name(): String =>
    "bits/bitmap/Iterators with shift"

  fun apply(h: TestHelper) =>
    h.log("Iterators with shift")
    let b = BitMap(70, 100)
    b.set(70)
    b.set(99)
    
    h.log("Forward keys")
    var count: USize = 0
    for k in b.keys() do
      if count == 0 then
        h.assert_eq[USize](70, k)
      elseif count == 1 then
        h.assert_eq[USize](99, k)
      end
      count = count + 1
    end
    h.assert_eq[USize](2, count)
    
    h.log("Backward keys")
    count = 0
    for k in b.keys(false) do
      if count == 0 then
        h.assert_eq[USize](99, k)
      elseif count == 1 then
        h.assert_eq[USize](70, k)
      end
      count = count + 1
    end
    h.assert_eq[USize](2, count)

    h.log("Values (bit 0)")
    let b2 = BitMap(0, 10)
    b2.set(0)
    count = 0
    var bit0_found = false
    for v in b2.values() do
      if (count == 0) and v then
        bit0_found = true
      end
      count = count + 1
    end
    h.assert_true(bit0_found)
    h.assert_eq[USize](1, count)

class iso _TestKeysIteration is UnitTest
  fun name(): String => "bitsx/BitMap/keys"

  fun apply(h: TestHelper) =>
    let b = BitMap(70, 100)
    b.set(70)
    b.set(99)
    
    var count: USize = 0
    for k in b.keys() do
      if count == 0 then
        h.assert_eq[USize](70, k)
      elseif count == 1 then
        h.assert_eq[USize](99, k)
      end
      count = count + 1
    end
    h.assert_eq[USize](2, count)
    
    // Backward
    count = 0
    for k in b.keys(false) do
      if count == 0 then
        h.assert_eq[USize](99, k)
      elseif count == 1 then
        h.assert_eq[USize](70, k)
      end
      count = count + 1
    end
    h.assert_eq[USize](2, count)

class iso _TestValuesIteration is UnitTest
  fun name(): String => "bitsx/BitMap/values"

  fun apply(h: TestHelper) =>
    let b = BitMap(0, 10)
    b.set(0)
    var count: USize = 0
    var bit0_found = false
    for v in b.values() do
      if count == 0 then
        if v then bit0_found = true end
      end
      count = count + 1
    end
    h.assert_true(bit0_found)
    h.assert_eq[USize](1, count)


class iso _TestUnsetKeys is UnitTest
  """
  Verify that keys(tb=false) on a bitmap whose _low is not 64-bit aligned does
  not yield any padding bits (absolute indices [_shift*64, _low)).

  BitMap(70, 100) has _shift=1, _min_index=6, padding at absolute [64, 70).
  With bits 70 and 99 set the unset bits are exactly 71..98 (28 bits).
  Bug A (forward): old code started at _pos=0, yielding padding as unset bits.
  Bug B (backward): old code had no lower-bound guard, yielding padding after
  the lowest unset bit was returned.
  """
  fun name(): String => "bitsx/BitMap/keys/unset_no_padding"

  fun apply(h: TestHelper) =>
    let b = BitMap(70, 100)
    b.set(70)
    b.set(99)
    // Valid unset bits: 71..98 inclusive = 28 bits.

    // Forward unset — must start at 71, not at padding bit 64.
    var count: USize = 0
    var first_k: USize = 0
    var last_k: USize = 0
    for k in b.keys(true, false) do
      if count == 0 then first_k = k end
      last_k = k
      count = count + 1
    end
    h.assert_eq[USize](28, count,
      "forward unset count: got " + count.string() + " want 28 (padding would give 34)")
    h.assert_eq[USize](71, first_k,
      "forward unset first: got " + first_k.string() + " want 71 (padding would give 64)")
    h.assert_eq[USize](98, last_k)

    // Backward unset — must stop at 71, not continue into padding bit 69.
    count = 0
    for k in b.keys(false, false) do
      if count == 0 then first_k = k end
      last_k = k
      count = count + 1
    end
    h.assert_eq[USize](28, count,
      "backward unset count: got " + count.string() + " want 28 (padding would give 34)")
    h.assert_eq[USize](98, first_k)
    h.assert_eq[USize](71, last_k,
      "backward unset last: got " + last_k.string() + " want 71 (padding would give 64)")


class iso _TestMinIndexEdge is UnitTest
  """
  Edge case: the lowest set bit is exactly at _low when _low % 64 != 0.

  BitMap(65, 128) has _shift=1, _min_index=1, one padding bit at absolute 64.
  With only bit 65 set:
  - set-bit forward/backward must each yield exactly one key: 65.
  - unset-bit forward must yield 66..127 (62 bits), never 64.
  - unset-bit backward must yield 127..66 (62 bits), never 64.
  Bug B: backward used to step past 66 into pos 0 (absolute 64) after the fix
  of _max_index but before the _min_index guard was added.
  """
  fun name(): String => "bitsx/BitMap/keys/min_index_edge"

  fun apply(h: TestHelper) =>
    let b = BitMap(65, 128)
    b.set(65)

    // Set-bit forward: exactly bit 65.
    var count: USize = 0
    for k in b.keys(true, true) do
      h.assert_eq[USize](65, k)
      count = count + 1
    end
    h.assert_eq[USize](1, count, "set forward count")

    // Set-bit backward: exactly bit 65.
    count = 0
    for k in b.keys(false, true) do
      h.assert_eq[USize](65, k)
      count = count + 1
    end
    h.assert_eq[USize](1, count, "set backward count")

    // Unset-bit forward: 66..127 = 62 bits; must not include padding bit 64.
    count = 0
    var first_k: USize = 0
    for k in b.keys(true, false) do
      if count == 0 then first_k = k end
      count = count + 1
    end
    h.assert_eq[USize](62, count, "unset forward count")
    h.assert_eq[USize](66, first_k,
      "unset forward first: got " + first_k.string() + " want 66 (padding would give 64)")

    // Unset-bit backward: 127..66 = 62 bits; must not include padding bit 64.
    count = 0
    var last_k: USize = 0
    for k in b.keys(false, false) do
      last_k = k
      count = count + 1
    end
    h.assert_eq[USize](62, count, "unset backward count")
    h.assert_eq[USize](66, last_k,
      "unset backward last: got " + last_k.string() + " want 66 (padding would give 64)")


class iso _TestAlgebra is UnitTest
  """
  Boolean algebra.
  """
  fun name(): String =>
    "bits/bitmap/Boolean algebra"

  fun apply(h: TestHelper) =>
    h.log("Boolean algebra")
    let rand = Rand
    let low1 = 1234 + (rand.usize() % 567)
    let high1 = low1 + (rand.usize() % 890)
    let bs1 = BitMap(low1, high1)
    for i in Range(low1, high1) do
      if (rand.usize() % 2) == 0 then
        bs1.set(i)
      end
    end
    let low2 = 1234 + (rand.usize() % 567)
    let high2 = low2 + (rand.usize() % 567)
    let bs2 = BitMap(low2, high2)
    for i in Range(low2, high2) do
      if (rand.usize() % 2) == 0 then
        bs2.set(i)
      end
    end
    let low3 = 1234 + (rand.usize() % 567)
    let high3 = low3 + (rand.usize() % 567)
    let bs3 = BitMap(low3, high3)
    for i in Range(low3, high3) do
      if (rand.usize() % 2) == 0 then
        bs3.set(i)
      end
    end

    h.log("bs1 = " + bs1.formatted_string())
    h.log("bs2 = " + bs2.formatted_string())
    h.log("bs3 = " + bs3.formatted_string())

    let max_high = high1.max(high2).max(high3)
    let size12 = high1.max(high2)
    let size13 = high1.max(high3)
    let size23 = high2.max(high3)
    let size = max_high
    let empty = BitMap(0, size)
    let full = BitMap(0, size).set_range_in_place(0, size)

    h.log("Morgan laws: not (p and q) == (not p) or (not q)")
    let abs1' = (bs1 and bs2).flip_range(0, size12)
    let abs1'' = bs1.flip_range(0, size12) or bs2.flip_range(0, size12)
    h.assert_true(abs1' == abs1'')
    h.log("abs1'  = " + abs1'.formatted_string())
    h.log("abs1'' = " + abs1''.formatted_string())

    h.log("Morgan laws: not (p or q) == (not p) and (not q)")
    let abs2' = (bs1 or bs2).flip_range(0, size12)
    let abs2'' = bs1.flip_range(0, size12) and bs2.flip_range(0, size12)
    h.assert_true(abs2' == abs2'')
    h.log("abs2'  = " + abs2'.formatted_string())
    h.log("abs2'' = " + abs2''.formatted_string())

    h.log("Distributivity: p or (q and r) = (p or q) and (p or r)")
    let abs3' = bs1 or (bs2 and bs3)
    let abs3'' = (bs1 or bs2) and (bs1 or bs3)
    h.assert_true(abs3' == abs3'')
    h.log("abs3'  = " + abs3'.formatted_string())
    h.log("abs3'' = " + abs3''.formatted_string())

    h.log("Distributivity: p and (q or r) = (p and q) or (p and r)")
    let abs4' = bs1 and (bs2 or bs3)
    let abs4'' = (bs1 and bs2) or (bs1 and bs3)
    h.assert_true(abs4' == abs4'')
    h.log("abs4'  = " + abs4'.formatted_string())
    h.log("abs4'' = " + abs4''.formatted_string())

    h.log("Associativity: p and (q and r) = (p and q) and r")
    let abs5' = bs1 and (bs2 and bs3)
    let abs5'' = (bs1 and bs2) and bs3
    h.assert_true(abs5' == abs5'')
    h.log("abs5'  = " + abs5'.formatted_string())
    h.log("abs5'' = " + abs5''.formatted_string())

    h.log("Associativity: p or (q or r) = (p or q) or r")
    let abs6' = bs1 or (bs2 or bs3)
    let abs6'' = (bs1 or bs2) or bs3
    h.assert_true(abs6' == abs6'')
    h.log("abs6'  = " + abs6'.formatted_string())
    h.log("abs6'' = " + abs6''.formatted_string())

    h.log("Associativity: p xor (q xor r) = (p xor q) xor r")
    let abs7' = bs1 xor (bs2 xor bs3)
    let abs7'' = (bs1 xor bs2) xor bs3
    h.assert_true(abs7' == abs7'')
    h.log("abs7'  = " + abs7'.formatted_string())
    h.log("abs7'' = " + abs7''.formatted_string())

    h.log("Idempotence: p and p = p")
    let abs8 = bs1 and bs1
    h.assert_true(abs8 == bs1)
    h.log("abs8  = " + abs8.formatted_string())
    h.log("bs1   = " + bs1.formatted_string())

    h.log("Idempotence: p or p = p")
    let abs9 = bs2 or bs2
    h.assert_true(abs9 == bs2)
    h.log("abs9  = " + abs9.formatted_string())
    h.log("bs2   = " + bs2.formatted_string())

    h.log("Exclusion: (p xor q) = (p or q) and (not p or not q)")
    let abs10' = bs1 xor bs2
    let abs10'' = (bs1 or bs2) and (bs1.flip_range(0, size12) or bs2.flip_range(0, size12))
    h.assert_true(abs10' == abs10'')
    h.log("abs10'  = " + abs10'.formatted_string())
    h.log("abs10'' = " + abs10''.formatted_string())

    h.log("Exclusion: (p xor q) = (p and not q) or (not p and q)")
    let abs11' = bs1 xor bs2
    let abs11'' = (bs1 and bs2.flip_range(0, size12)) or (bs1.flip_range(0, size12) and bs2)
    h.assert_true(abs11' == abs11'')
    h.log("abs11'  = " + abs11'.formatted_string())
    h.log("abs11'' = " + abs11''.formatted_string())

    h.log("Commutativity: p or q = q or p")
    let abs12' = bs1 or bs2
    let abs12'' = bs2 or bs1
    h.assert_true(abs12' == abs12'')
    h.log("abs12'  = " + abs12'.formatted_string())
    h.log("abs12'' = " + abs12''.formatted_string())

    h.log("Commutativity: p and q = q and p")
    let abs13' = bs3 or bs2
    let abs13'' = bs2 or bs3
    h.assert_true(abs13' == abs13'')
    h.log("abs13'  = " + abs13'.formatted_string())
    h.log("abs13'' = " + abs13''.formatted_string())

    h.log("Commutativity: p xor q = q xor p")
    let abs14' = bs3 xor bs1
    let abs14'' = bs1 xor bs3
    h.assert_true(abs14' == abs14'')
    h.log("abs14'  = " + abs14'.formatted_string())
    h.log("abs14'' = " + abs14''.formatted_string())

    h.log("Nop: p and FULL = p")
    let abs15 = bs3 and full
    h.assert_true(abs15 == bs3)
    h.log("abs15 = " + abs15.formatted_string())
    h.log("bs3   = " + bs3.formatted_string())

    h.log("Nop: p or EMPTY = p")
    let abs16 = bs2 or empty
    h.assert_true(abs16 == bs2)
    h.log("abs16 = " + abs16.formatted_string())
    h.log("abs2  = " + bs2.formatted_string())

    h.log("Null set: p and EMPTY = EMPTY")
    let abs17 = bs2 and empty
    h.assert_true(abs17 == empty)
    h.log("abs17 = " + abs17.formatted_string())
    h.log("empty = " + empty.formatted_string())

    h.log("Absorbing set: p or FULL = FULL")
    let abs18 = bs3 or full
    h.assert_true(abs18 == full)
    h.log("abs18 = " + abs18.formatted_string())
    h.log("full  = " + full.formatted_string())

    h.log("Double negation: not (not p) = p")
    let abs19 = bs3.flip_range(0, bs3.size()).flip_range(0, bs3.size())
    h.assert_true(abs19 == bs3)
    h.log("abs19 = " + abs19.formatted_string())
    h.log("bs3   = " + bs3.formatted_string())

    h.log("Equality: (p = q) = (p and q) or (not p and not q)")
    for i in Range(0, bs1.size().min(bs2.size())) do
      let abs20' = bs1(i) == bs2(i)
      let abs20'' = (bs1(i) and bs2(i)) or ((not bs1(i)) and (not bs2(i)))
      h.assert_true(abs20' == abs20'')
      h.log("abs20'  = " + abs20'.string())
      h.log("abs20'' = " + abs20''.string())
    end

    h.log("Xor properties: p xor EMPTY = p")
    let abs21 = bs1 xor empty
    h.assert_true(abs21 == bs1)
    h.log("abs21 = " + abs21.formatted_string())
    h.log("bs1   = " + bs1.formatted_string())

    h.log("Xor properties: p xor p = EMPTY")
    let abs22 = bs1 xor bs1
    h.assert_true(abs22 == empty)
    h.log("abs22 = " + abs22.formatted_string())
    h.log("empty = " + empty.formatted_string())


class iso _TestMin is UnitTest
  """
  Tests for the min() function, which returns the index of the lowest set bit.
  Complements the existing max() coverage in other test classes.
  """
  fun name(): String =>
    "bits/bitmap/min"

  fun apply(h: TestHelper) =>
    h.log("min() on empty BitMap(0,0) raises error")
    h.assert_error({() ? => BitMap(0, 0).min()?})

    h.log("min() on default BitMap with no bits set raises error")
    h.assert_error({() ? => BitMap.create().min()?})

    h.log("min() on single bit at 0")
    let bs1 = BitMap
    bs1.set(0)
    h.assert_true(try bs1.min()? == 0 else false end)

    h.log("min() on single bit at 63 (last position in first U64 word)")
    let bs2 = BitMap
    bs2.set(63)
    h.assert_true(try bs2.min()? == 63 else false end)

    h.log("min() on single bit at 64 (first position in second U64 word)")
    let bs3 = BitMap
    bs3.set(64)
    h.assert_true(try bs3.min()? == 64 else false end)

    h.log("min() returns lowest of multiple bits across multiple words")
    let bs4 = BitMap
    bs4.set(100)
    bs4.set(42)
    bs4.set(7)
    bs4.set(300)
    h.assert_true(try bs4.min()? == 7 else false end)

    h.log("min() with non-zero _low bound")
    let bs5 = BitMap(128, 256)
    bs5.set(130)
    bs5.set(200)
    h.assert_true(try bs5.min()? == 130 else false end)

    h.log("min() after unsetting the current minimum")
    let bs6 = BitMap
    bs6.set(5)
    bs6.set(15)
    bs6.unset(5)
    h.assert_true(try bs6.min()? == 15 else false end)

    h.log("min() raises error after all bits are unset")
    bs6.unset(15)
    h.assert_error({() ? => bs6.min()?})

    h.log("min() from from_string: '0b_10001000' has bits 3 and 7 set")
    let bs7 = try BitMap.from_string("0b_10001000")? else BitMap end
    h.assert_true(try bs7.min()? == 3 else false end)
    h.assert_true(try bs7.max()? == 7 else false end)

    h.log("min() equals max() for a single-bit bitmap")
    let bs8 = BitMap
    bs8.set(127)
    h.assert_true(try bs8.min()? == 127 else false end)
    h.assert_true(try bs8.max()? == 127 else false end)

    h.log("min() is consistent with set_range_in_place: [10, 50)")
    let bs9 = BitMap
    bs9.set_range_in_place(10, 50)
    h.assert_true(try bs9.min()? == 10 else false end)
    h.assert_true(try bs9.max()? == 49 else false end)

    h.log("min() and max() span multiple words correctly")
    let bs10 = BitMap
    bs10.set(1)
    bs10.set(500)
    h.assert_true(try bs10.min()? == 1 else false end)
    h.assert_true(try bs10.max()? == 500 else false end)

    h.log("min() at the exact _low of a non-zero-low bitmap")
    let bs11 = BitMap(64, 128)
    bs11.set(64)
    h.assert_true(try bs11.min()? == 64 else false end)


class iso _TestNotOp is UnitTest
  """
  Tests for not_in_place() and op_not().
  """
  fun name(): String =>
    "bits/bitmap/not operation"

  fun apply(h: TestHelper) =>
    h.log("not_in_place() on empty BitMap(0,0) is a no-op")
    let bs0 = BitMap(0, 0)
    bs0.not_in_place()
    h.assert_true(bs0.is_empty())

    h.log("not_in_place() on empty aligned range [0,8) sets all 8 bits")
    let bs1 = BitMap(0, 8)
    bs1.not_in_place()
    h.assert_true(bs1.cardinality() == 8)
    h.assert_true(try bs1.min()? == 0 else false end)
    h.assert_true(try bs1.max()? == 7 else false end)

    h.log("not_in_place() on all-set [0,8) gives empty")
    let bs2 = BitMap(0, 8)
    bs2.set_range_in_place(0, 8)
    bs2.not_in_place()
    h.assert_true(bs2.is_empty())

    h.log("not_in_place() on partial [0,16): bits 4-11 set -> 0-3 and 12-15 set")
    let bs3 = BitMap(0, 16)
    bs3.set_range_in_place(4, 12)
    h.assert_true(bs3.cardinality() == 8)
    bs3.not_in_place()
    h.assert_true(bs3.cardinality() == 8)
    h.assert_true(bs3(0))
    h.assert_true(bs3(3))
    h.assert_false(bs3(4))
    h.assert_false(bs3(11))
    h.assert_true(bs3(12))
    h.assert_true(bs3(15))

    h.log("double not_in_place() is identity")
    let bs4 = BitMap(0, 64)
    bs4.set(10)
    bs4.set(42)
    bs4.set_range_in_place(20, 40)
    let bs4_clone = bs4.clone()
    bs4.not_in_place()
    bs4.not_in_place()
    h.assert_true(bs4 == bs4_clone)

    h.log("op_not() does not modify the original")
    let bs5 = BitMap(0, 64)
    bs5.set_range_in_place(0, 32)
    let bs5_clone = bs5.clone()
    let bs5_not = bs5.op_not()
    h.assert_true(bs5 == bs5_clone)
    h.assert_false(bs5 == bs5_not)
    h.assert_true(bs5_not.cardinality() == 32)

    h.log("op_not() and not_in_place() produce the same result")
    let bs6 = BitMap(0, 128)
    bs6.set(0)
    bs6.set(63)
    bs6.set(64)
    bs6.set(127)
    bs6.set_range_in_place(10, 50)
    let bs6_op_not = bs6.op_not()
    let bs6_in_place = bs6.clone()
    bs6_in_place.not_in_place()
    h.assert_true(bs6_op_not == bs6_in_place)

    h.log("not_in_place() with aligned non-zero _low: BitMap(64, 128)")
    let bs7 = BitMap(64, 128)
    bs7.set_range_in_place(64, 72)
    bs7.not_in_place()
    h.assert_true(bs7.cardinality() == 56)
    h.assert_true(try bs7.min()? == 72 else false end)
    h.assert_true(try bs7.max()? == 127 else false end)

    h.log("not_in_place() with non-aligned high bound: BitMap(0, 12)")
    let bs8 = BitMap(0, 12)
    bs8.set_range_in_place(0, 6)
    bs8.not_in_place()
    h.assert_true(bs8.cardinality() == 6)
    h.assert_true(try bs8.min()? == 6 else false end)
    h.assert_true(try bs8.max()? == 11 else false end)

    h.log("not_in_place() with non-aligned low bound: BitMap(4, 60)")
    let bs9 = BitMap(4, 60)
    bs9.not_in_place()
    h.assert_true(bs9.cardinality() == 56)
    h.assert_true(try bs9.min()? == 4 else false end)
    h.assert_true(try bs9.max()? == 59 else false end)

    h.log("not_in_place() on full range [0, 64) sets all 64 bits")
    let bs10 = BitMap(0, 64)
    bs10.not_in_place()
    h.assert_true(bs10.cardinality() == 64)
    h.assert_true(try bs10.min()? == 0 else false end)
    h.assert_true(try bs10.max()? == 63 else false end)

    h.log("not_in_place() on range spanning two words [0, 65)")
    let bs11 = BitMap(0, 65)
    bs11.not_in_place()
    h.assert_true(bs11.cardinality() == 65)
    h.assert_true(try bs11.min()? == 0 else false end)
    h.assert_true(try bs11.max()? == 64 else false end)


class iso _TestHexDump is UnitTest
  """
  Tests for hex_dump(), which returns a hexadecimal string representation.
  """
  fun name(): String =>
    "bits/bitmap/hex dump"

  fun apply(h: TestHelper) =>
    h.log("hex_dump() on empty BitMap(0,0)")
    h.assert_true(BitMap(0, 0).hex_dump() == "[as U64: ]")

    h.log("hex_dump() starts with '[as U64: ' and ends with ']'")
    let bs1 = BitMap
    bs1.set(0)
    h.assert_true(bs1.hex_dump().substring(0, 9) == "[as U64: ")
    h.assert_true(
      try bs1.hex_dump()(bs1.hex_dump().size() - 1)? == ']' else false end)

    h.log("hex_dump() is deterministic for the same bitmap")
    let bs2 = try BitMap.from_string("0b_11001010")? else BitMap end
    h.assert_true(bs2.hex_dump() == bs2.hex_dump())

    h.log("hex_dump() differs for bitmaps with different bits set")
    let bs3 = BitMap
    bs3.set(0)
    let bs4 = BitMap
    bs4.set(1)
    h.assert_false(bs3.hex_dump() == bs4.hex_dump())

    h.log("hex_dump() for single bit at 0: '[as U64: 0x00000001]'")
    let bs5 = BitMap
    bs5.set(0)
    h.assert_eq[String](bs5.hex_dump(), "[as U64: 0x00000001]")

    h.log("hex_dump() for two-word bitmap is longer than single-word dump")
    let bs6 = BitMap(0, 128)
    bs6.set(0)
    bs6.set(64)
    h.assert_true(bs6.hex_dump().substring(0, 9) == "[as U64: ")
    h.assert_true(
      try bs6.hex_dump()(bs6.hex_dump().size() - 1)? == ']' else false end)
    h.assert_true(bs6.hex_dump().size() > bs1.hex_dump().size())

    h.log("hex_dump() for all-zeros single-word bitmap")
    h.assert_eq[String](BitMap(0, 64).hex_dump(), "[as U64: 0x00000000]")

    h.log("hex_dump() clone produces same dump as original")
    let bs8 = try BitMap.from_string("0b_10110101_11001010")? else BitMap end
    h.assert_true(bs8.hex_dump() == bs8.clone().hex_dump())


class iso _TestConversionWithShift is UnitTest
  """
  Tests for numeric conversion functions (u8..u64, i8..i64, usize, isize,
  ulong, ilong) when the bitmap has a non-zero _shift (i.e. _low >= 64).
  These conversions are documented to return 0 for non-zero shifts.
  """
  fun name(): String =>
    "bits/bitmap/conversions with non-zero shift"

  fun apply(h: TestHelper) =>
    h.log("Conversions return 0 for BitMap(64, 128) (_shift = 1)")
    let bs = BitMap(64, 128)
    bs.set(64)
    bs.set(100)
    h.assert_true(bs.u8() == 0)
    h.assert_true(bs.u16() == 0)
    h.assert_true(bs.u32() == 0)
    h.assert_true(bs.u64() == 0)
    h.assert_true(bs.i8() == 0)
    h.assert_true(bs.i16() == 0)
    h.assert_true(bs.i32() == 0)
    h.assert_true(bs.i64() == 0)
    h.assert_true(bs.usize() == 0)
    h.assert_true(bs.isize() == 0)
    h.assert_true(bs.ulong() == 0)
    h.assert_true(bs.ilong() == 0)

    h.log("Conversions return correct values for non-shifted BitMap (_shift = 0)")
    let bs2 = BitMap
    bs2.set(0)
    h.assert_true(bs2.u8() == 1)
    h.assert_true(bs2.u16() == 1)
    h.assert_true(bs2.u32() == 1)
    h.assert_true(bs2.u64() == 1)
    h.assert_true(bs2.i8() == 1)
    h.assert_true(bs2.i16() == 1)
    h.assert_true(bs2.i32() == 1)
    h.assert_true(bs2.i64() == 1)
    h.assert_true(bs2.usize() == 1)
    h.assert_true(bs2.isize() == 1)
    h.assert_true(bs2.ulong() == 1)
    h.assert_true(bs2.ilong() == 1)

    h.log("Conversions at word boundary: bit 7 set")
    let bs3 = BitMap
    bs3.set(7)
    h.assert_true(bs3.u8() == 128)
    h.assert_true(bs3.i8() == -128)

    h.log("Conversions at word boundary: bit 15 set")
    let bs4 = BitMap
    bs4.set(15)
    h.assert_true(bs4.u16() == 32768)
    h.assert_true(bs4.i16() == -32768)

    h.log("u8/i8 truncate higher bits correctly")
    let bs5 = BitMap
    bs5.set_range_in_place(0, 16)
    h.assert_true(bs5.u8() == U8.max_value())
    h.assert_true(bs5.i8() == -1)

    h.log("Conversion with empty _size returns 0")
    let bs6 = BitMap(0, 0)
    h.assert_true(bs6.u128() == 0)
    h.assert_true(bs6.i128() == 0)


class iso _TestInplaceSetOps is UnitTest
  """
  Direct tests for and_in_place(), or_in_place(), xor_in_place(), and
  and_not_in_place(). These are typically exercised indirectly through op_and,
  op_or, op_xor, and and_not, but this class tests them directly.
  """
  fun name(): String =>
    "bits/bitmap/in-place set operations"

  fun apply(h: TestHelper) =>
    let s1 = "0b_11110000"
    let s2 = "0b_10101010"
    let bs1 = try BitMap.from_string(s1)? else BitMap end
    let bs2 = try BitMap.from_string(s2)? else BitMap end

    h.log("and_in_place() result matches op_and")
    let and_expected = bs1.op_and(bs2)
    let and_result = bs1.clone()
    and_result.and_in_place(bs2)
    h.assert_true(and_result == and_expected)

    h.log("or_in_place() result matches op_or")
    let or_expected = bs1.op_or(bs2)
    let or_result = bs1.clone()
    or_result.or_in_place(bs2)
    h.assert_true(or_result == or_expected)

    h.log("xor_in_place() result matches op_xor")
    let xor_expected = bs1.op_xor(bs2)
    let xor_result = bs1.clone()
    xor_result.xor_in_place(bs2)
    h.assert_true(xor_result == xor_expected)

    h.log("and_not_in_place() result matches and_not")
    let anot_expected = bs1.and_not(bs2)
    let anot_result = bs1.clone()
    anot_result.and_not_in_place(bs2)
    h.assert_true(anot_result == anot_expected)

    h.log("and_in_place() known value: 0b_11110000 AND 0b_10101010 = 0b_10100000")
    let a1 = try BitMap.from_string(s1)? else BitMap end
    a1.and_in_place(bs2)
    h.assert_true(a1.formatted_string() == "0b_10100000")

    h.log("or_in_place() known value: 0b_11110000 OR 0b_10101010 = 0b_11111010")
    let a2 = try BitMap.from_string(s1)? else BitMap end
    a2.or_in_place(bs2)
    h.assert_true(a2.formatted_string() == "0b_11111010")

    h.log("xor_in_place() known value: 0b_11110000 XOR 0b_10101010 = 0b_01011010")
    let a3 = try BitMap.from_string(s1)? else BitMap end
    a3.xor_in_place(bs2)
    h.assert_true(a3.formatted_string() == "0b_01011010")

    h.log("and_not_in_place() known value: 0b_11110000 AND NOT 0b_10101010 = 0b_01010000")
    let a4 = try BitMap.from_string(s1)? else BitMap end
    a4.and_not_in_place(bs2)
    h.assert_true(a4.formatted_string() == "0b_01010000")

    h.log("and_in_place() on empty this is a no-op")
    let empty = BitMap(0, 0)
    empty.and_in_place(bs1)
    h.assert_true(empty.is_empty())

    h.log("and_not_in_place() on empty this is a no-op")
    let empty2 = BitMap(0, 0)
    empty2.and_not_in_place(bs1)
    h.assert_true(empty2.is_empty())

    h.log("xor_in_place() with itself = all zeros")
    let a5 = try BitMap.from_string(s1)? else BitMap end
    a5.xor_in_place(a5.clone())
    h.assert_true(a5.is_empty())

    h.log("or_in_place() with itself = identity")
    let a6 = try BitMap.from_string(s2)? else BitMap end
    let a6_clone = a6.clone()
    a6.or_in_place(a6.clone())
    h.assert_true(a6 == a6_clone)

    h.log("and_in_place() with non-overlapping ranges = empty")
    let lo = BitMap(0, 64)
    lo.set_range_in_place(0, 32)
    let hi = BitMap(0, 64)
    hi.set_range_in_place(32, 64)
    lo.and_in_place(hi)
    h.assert_true(lo.is_empty())

    h.log("or_in_place() with non-overlapping ranges = union")
    let lo2 = BitMap(0, 64)
    lo2.set_range_in_place(0, 32)
    let hi2 = BitMap(0, 64)
    hi2.set_range_in_place(32, 64)
    lo2.or_in_place(hi2)
    h.assert_true(lo2.cardinality() == 64)

    h.log("xor_in_place() with non-overlapping ranges = union")
    let lo3 = BitMap(0, 64)
    lo3.set_range_in_place(0, 32)
    let hi3 = BitMap(0, 64)
    hi3.set_range_in_place(32, 64)
    lo3.xor_in_place(hi3)
    h.assert_true(lo3.cardinality() == 64)


class iso _TestCompactFull is UnitTest
  """
  Tests for compact() on non-empty bitmaps. These tests document the correct
  expected behavior: compact() must preserve all set bits while reducing the
  internal storage footprint.
  """
  fun name(): String =>
    "bits/bitmap/compact non-empty"

  fun apply(h: TestHelper) =>
    h.log("compact() preserves bits for a single-word bitmap")
    let bs1 = BitMap(0, 64)
    bs1.set(0)
    bs1.set(63)
    let card1 = bs1.cardinality()
    bs1.compact()
    h.assert_true(bs1.cardinality() == card1)
    h.assert_true(try bs1.min()? == 0 else false end)
    h.assert_true(try bs1.max()? == 63 else false end)

    h.log("compact() preserves cardinality for bits in words 0 and 1")
    let bs2 = BitMap(0, 128)
    bs2.set(10)
    bs2.set(100)
    let card2 = bs2.cardinality()
    bs2.compact()
    h.assert_true(bs2.cardinality() == card2,
      "compact() must preserve all " + card2.string() + " bits")

    h.log("compact() preserves min and max after compaction")
    let bs3 = BitMap(0, 192)
    bs3.set(10)
    bs3.set(150)
    let min3 = try bs3.min()? else USize.max_value() end
    let max3 = try bs3.max()? else 0 end
    bs3.compact()
    h.assert_true(try bs3.min()? == min3 else false end,
      "compact() must preserve min bit at " + min3.string())
    h.assert_true(try bs3.max()? == max3 else false end,
      "compact() must preserve max bit at " + max3.string())

    h.log("compact() preserves all bits in a three-word bitmap")
    let bs4 = BitMap(0, 256)
    bs4.set(10)
    bs4.set(100)
    bs4.set(150)
    let card4 = bs4.cardinality()
    bs4.compact()
    h.assert_true(bs4.cardinality() == card4,
      "compact() must preserve all " + card4.string() + " bits")

    h.log("compact() reduces size when leading zero words are present")
    let bs5 = BitMap(0, 256)
    bs5.set(200)
    bs5.set(250)
    h.assert_true(bs5.size() == 256)
    bs5.compact()
    h.assert_true(bs5.size() <= 64,
      "compact() should reduce size from 256 to at most 64")
    h.assert_true(bs5.cardinality() == 2,
      "compact() must preserve both bits at 200 and 250")

    h.log("compact() on empty bitmap leaves bitmap empty")
    let bs6 = BitMap(0, 256)
    bs6.compact()
    h.assert_true(bs6.is_empty())
    h.assert_true(bs6.size() == 0)

    h.log("compact() is idempotent: compacting twice same as compacting once")
    let bs7 = BitMap(0, 128)
    bs7.set(5)
    bs7.set(70)
    bs7.compact()
    let card7 = bs7.cardinality()
    let min7 = try bs7.min()? else USize.max_value() end
    let max7 = try bs7.max()? else 0 end
    bs7.compact()
    h.assert_true(bs7.cardinality() == card7)
    h.assert_true(try bs7.min()? == min7 else false end)
    h.assert_true(try bs7.max()? == max7 else false end)


class iso _TestApplyOutOfBounds is UnitTest
  """
  Tests that apply() (the [] operator) returns false for indices outside the
  bitmap's current [_low, _high) range, and true/false for indices in range.
  """
  fun name(): String =>
    "bits/bitmap/apply out-of-bounds"

  fun apply(h: TestHelper) =>
    h.log("apply() on empty BitMap(0,0) always returns false")
    let bs0 = BitMap(0, 0)
    h.assert_false(bs0(0))
    h.assert_false(bs0(100))

    h.log("apply() on BitMap(64, 128): below _low returns false")
    let bs1 = BitMap(64, 128)
    bs1.set(64)
    bs1.set(127)
    h.assert_false(bs1(0))
    h.assert_false(bs1(63))

    h.log("apply() on BitMap(64, 128): at _high (exclusive) returns false")
    h.assert_false(bs1(128))
    h.assert_false(bs1(200))

    h.log("apply() on BitMap(64, 128): in-range returns correct value")
    h.assert_true(bs1(64))
    h.assert_true(bs1(127))
    h.assert_false(bs1(65))
    h.assert_false(bs1(126))

    h.log("apply() just below and at _low boundary")
    let bs2 = BitMap(10, 20)
    bs2.set(10)
    h.assert_false(bs2(9))
    h.assert_true(bs2(10))
    h.assert_false(bs2(20))

    h.log("apply() is false for unset bit within range")
    let bs3 = BitMap(0, 64)
    bs3.set(32)
    h.assert_false(bs3(31))
    h.assert_true(bs3(32))
    h.assert_false(bs3(33))

    h.log("update() outside current range extends bitmap")
    let bs4 = BitMap(0, 64)
    bs4(100) = true
    h.assert_true(bs4(100))
    h.assert_true(bs4.cardinality() == 1)

    h.log("flip() outside current range extends bitmap and sets bit")
    let bs5 = BitMap(0, 64)
    bs5.flip(200)
    h.assert_true(bs5(200))
    h.assert_true(bs5.cardinality() == 1)


class iso _TestFromStringEdge is UnitTest
  """
  Edge case tests for from_string(), supplementing the basic coverage in
  _TestCreation.
  """
  fun name(): String =>
    "bits/bitmap/from_string edge cases"

  fun apply(h: TestHelper) =>
    h.log("from_string() with invalid digit '2' raises error")
    h.assert_error({() ? => BitMap.from_string("0b_1102")?})

    h.log("from_string() with space character raises error")
    h.assert_error({() ? => BitMap.from_string("0b 1010")?})

    h.log("from_string() with only separators produces empty bitmap")
    let bs1 = try BitMap.from_string("0b___")? else BitMap(0, 1) end
    h.assert_true(bs1.is_empty())

    h.log("from_string() with multiple consecutive separators is valid")
    let bs2 = try BitMap.from_string("0b__1__0__")? else BitMap end
    h.assert_true(bs2.cardinality() == 1)

    h.log("from_string() with all 1s: 0b_11111111")
    let bs3 = try BitMap.from_string("0b_11111111")? else BitMap end
    h.assert_true(bs3.cardinality() == 8)
    h.assert_true(try bs3.min()? == 0 else false end)
    h.assert_true(try bs3.max()? == 7 else false end)

    h.log("from_string() with all 0s: 0b_00000000")
    let bs4 = try BitMap.from_string("0b_00000000")? else BitMap(0, 1) end
    h.assert_true(bs4.is_empty())

    h.log("from_string() round-trip: from_string -> formatted_string preserves bits")
    let s = "0b_10110101"
    let bs5 = try BitMap.from_string(s)? else BitMap end
    h.assert_true(bs5.formatted_string() == s)

    h.log("from_string() with 64-bit value (single word exactly)")
    let s64 = "0b_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111"
    let bs6 = try BitMap.from_string(s64)? else BitMap end
    h.assert_true(bs6.cardinality() == 64)
    h.assert_true(try bs6.min()? == 0 else false end)
    h.assert_true(try bs6.max()? == 63 else false end)

    h.log("from_string() with 65-bit value (spans two words)")
    let bs7 = try
      BitMap.from_string(
        "0b_1_11111111_11111111_11111111_11111111_11111111_11111111_11111111_11111111")?
    else
      BitMap
    end
    h.assert_true(bs7.cardinality() == 65)
    h.assert_true(try bs7.min()? == 0 else false end)
    h.assert_true(try bs7.max()? == 64 else false end)

    h.log("from_string() single bit: '0b1' sets bit 0")
    let bs8 = try BitMap.from_string("0b1")? else BitMap end
    h.assert_true(bs8.cardinality() == 1)
    h.assert_true(try bs8.min()? == 0 else false end)

    h.log("from_string() single bit: '0b10' sets bit 1 only")
    let bs9 = try BitMap.from_string("0b10")? else BitMap end
    h.assert_true(bs9.cardinality() == 1)
    h.assert_true(try bs9.min()? == 1 else false end)

    h.log("from_string() + string() idempotence")
    let rand = Rand
    for i in Range(0, 100) do
      // Generate a random-sized bitmap
      let size: USize = (129 + rand.u8()).usize()
      let st = String(size + 2)
      st.append("0b")
      for j in Range(0, size) do
        let c = '0' + (rand.u8() % 2)
        st.push(c)
      end

      h.log("Generated st=" + st)
      h.assert_eq[String](try BitMap.from_string(st)?.string() else "" end, st.clone())
    end


class iso _TestFormat is UnitTest
  """
  Formatting.
  """
  fun name(): String =>
    "bits/bitmap/format"

  fun apply(h: TestHelper) =>
    h.log("Default format")
    // format() outputs exactly _high bits (8 here), with prefix and grouping.
    let s1 = "0b_1101_0010"
    h.assert_eq[String](try BitMap.from_string(s1)?.format() else "" end,
                      "0b1101_0010")
    h.assert_eq[String](try BitMap.from_string(s1)?.format("#0b") else "" end,
                      "0b11010010")
    h.assert_eq[String](try BitMap.from_string(s1)?.format("#0x") else "" end,
                      "0xd2")
    h.assert_eq[String](try BitMap.from_string(s1)?.format("#0X") else "" end,
                      "0XD2")

    let s2 = "0b_1101_0010_1111_0000_0110_1110_0011_0101"
    h.assert_eq[String](try BitMap.from_string(s2)?.format() else "" end,
                      "0b1101_0010_1111_0000_0110_1110_0011_0101")
    h.assert_eq[String](try BitMap.from_string(s2)?.format("#0_b") else "" end,
                      "0b1101_0010_1111_0000_0110_1110_0011_0101")
    h.assert_eq[String](try BitMap.from_string(s2)?.format("#0_x") else "" end,
                      "0xd2f0_6e35")
    h.assert_eq[String](try BitMap.from_string(s2)?.format("#0_X") else "" end,
                      "0XD2F0_6E35")

    let rand = Rand
    for i in Range(0, 10) do
      // Generate >128-bits bitmap
      let size: USize = (129 + rand.u8()).usize()
      let s = String(size + 2)
      s.append("0b")
      for j in Range(0, size) do
        let c = '0' + (rand.u8() % 2)
        s.push(c)
      end

      h.log("Generated s=" + s)
      h.assert_eq[String](try BitMap.from_string(s)?.format("#0b") else "" end, s.clone())
    end

    for i in Range(0, 10) do
      // Generate >128-bits bitmap
      let size: USize = (129 + rand.u8()).usize()
      let s = String(size + 2 + (size / 4))
      s.append("0b")
      for j in Range(0, size) do
        if ((((size - j) % 4) == 0) and (j != 0)) then
          s.push('_')
        end
        let c = '0' + (rand.u8() % 2)
        s.push(c)
      end

      h.log("Generated s=" + s)
      h.assert_eq[String](try BitMap.from_string(s)?.format("#0_b") else "" end, s.clone())
    end