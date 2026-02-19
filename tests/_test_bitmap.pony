// Tests for `BitMap` implementation.


use "pony_test"
use "random"
use "time"
use "collections"
use "format"

use "../bits"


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
    test(_TestAlgebra)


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
    let subs' = try subs41.get_range(a, b)? else BitMap end
    h.log(subs'.formatted_string())
    h.log("a=" + a.string() + ", b=" + b.string() + ", card=" + subs'.cardinality().string())
    h.assert_true(subs'.cardinality() == (b - a), "a/b")

    let a': USize = 0
    let b': USize = 128
    let subs'' = try subs41.get_range(a', b')? else BitMap end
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
    let rand = Rand(Time.millis())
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
    let s = "0b_11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let bs = try
      BitMap.from_string(s) ?
    else
      BitMap
    end

    h.assert_false(bs.is_empty())

    // The expected result has 128 bits
    let s_default = "0b_00000000_00000000_00000000_00000000_00000000_00000000_00000000_11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    h.log("String representation")
    h.log("bs = " + bs.string())
    h.assert_true(bs.string() == s_default)

    // Variations
    let s_short_nosep_nopref = "110001111001010010010010001000010111010110101010010001001000100011111001"
    let s_short_nosep_pref = "0b110001111001010010010010001000010111010110101010010001001000100011111001"
    let s_short_sep_nopref = "11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_short_sep_pref = "0b_11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_long_nosep_nopref = "00000000000000000000000000000000000000000000000000000000110001111001010010010010001000010111010110101010010001001000100011111001"
    let s_long_nosep_pref = "0b00000000000000000000000000000000000000000000000000000000110001111001010010010010001000010111010110101010010001001000100011111001"
    let s_long_sep_nopref = "00000000_00000000_00000000_00000000_00000000_00000000_00000000_11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"
    let s_long_sep_pref = "0b_00000000_00000000_00000000_00000000_00000000_00000000_00000000_11000111_10010100_10010010_00100001_01110101_10101010_01000100_10001000_11111001"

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
      let rand = Rand(Time.millis())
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

    // Default string representation use binary prefix, leading 0s and separators
    h.assert_true(rbs.string() == rbs.formatted_string(where short = false, separator = true, prefix = true))
    h.log("Format rbs = " + rbs.formatted_string(where short = false, separator = true, prefix = true))


class iso _TestConversion is UnitTest
  """
  Numeric conversions.
  """
  fun name(): String =>
    "bits/bitmap/Numeric conversions"

  fun apply(h: TestHelper) =>
    //                   0x       81      Add some leading bits to test get_range()
    let s: String val = "0b_10000001" +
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
    let bs1 = try bs.get_range(0, U8(0).bitwidth().usize())? else BitMap end
    h.log("bs.u8 = " + Format.int[U8](bs.u8(), FormatHex))
    h.log("bs1.u8 = " + Format.int[U8](bs1.u8(), FormatHex))
    h.assert_true(bs.u8() == U8(0x79))
    h.assert_true(bs1.u8() == bs.u8())

    h.log("To I8")
    h.log("bs.i8 = " + Format.int[I8](bs.i8(), FormatHex))
    h.assert_true(bs.i8() == U8(0x79).i8())
    h.assert_true(bs1.i8() == bs.i8())

    h.log("To U16")
    let bs2 = try bs.get_range(0, U16(0).bitwidth().usize())? else BitMap end
    h.log("bs.u16 = " + Format.int[U16](bs.u16(), FormatHex))
    h.assert_true(bs.u16() == U16(0x8D79))
    h.assert_true(bs2.u16() == bs.u16())

    h.log("To I16")
    h.log("bs.i16 = " + Format.int[I16](bs.i16(), FormatHex))
    h.assert_true(bs.i16() == U16(0x8D79).i16())
    h.assert_true(bs2.i16() == bs.i16())

    h.log("To U32")
    let bs3 = try bs.get_range(0, U32(0).bitwidth().usize())? else BitMap end
    h.log("bs.u32 = " + Format.int[U32](bs.u32(), FormatHex))
    h.assert_true(bs.u32() == U32(0x810B8D79))
    h.assert_true(bs3.u32() == bs.u32())

    h.log("To I32")
    h.log("bs.i32 = " + Format.int[I32](bs.i32(), FormatHex))
    h.assert_true(bs.i32() == U32(0x810B8D79).i32())
    h.assert_true(bs3.i32() == bs.i32())

    h.log("To U64")
    let bs4 = try bs.get_range(0, U64(0).bitwidth().usize())? else BitMap end
    h.log("bs.u64 = " + Format.int[U64](bs.u64(), FormatHex))
    h.assert_true(bs.u64() == U64(0xBF665E25810B8D79))
    h.assert_true(bs4.u64() == bs.u64())

    h.log("To I64")
    h.log("bs.i64 = " + Format.int[I64](bs.i64(), FormatHex))
    h.assert_true(bs.i64() == U64(0xBF665E25810B8D79).i64())
    h.assert_true(bs4.i64() == bs.i64())

    h.log("To U128")
    let bs5 = try bs.get_range(0, U128(0).bitwidth().usize())? else BitMap end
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
    let bs6 = try bs.get_range(0, USize(0).bitwidth().usize())? else BitMap end
    h.log("bs.usize = " + Format.int[USize](bs.usize(), FormatHex))
    h.assert_true(bs.usize() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).usize())
    h.assert_true(bs6.usize() == bs.usize())

    h.log("To ISize")
    h.log("bs.isize = " + Format.int[ISize](bs.isize(), FormatHex))
    h.assert_true(bs.isize() == U128(0x202B9D7A9E2FE72ABF665E25810B8D79).isize())
    h.assert_true(bs6.isize() == bs.isize())

    h.log("To ULong")
    let bs7 = try bs.get_range(0, ULong(0).bitwidth().usize())? else BitMap end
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
    let subs01 = try bs0.get_range(10, 20)? else BitMap end
    h.log("subs01 = " + subs01.formatted_string())
    h.assert_true(subs01 == bs0)

    h.log("From 0 range: [0, 8)")
    h.log("bs1    = " + bs1.formatted_string())
    let subs11 = try bs1.get_range(0, 8)? else BitMap end
    h.log("subs11 = " + subs11.formatted_string())
    h.assert_true(subs11.formatted_string() == "0b_11111111")

    h.log("1 bit: [17, 18)")
    let subs12 = try bs1.get_range(17, 18)? else BitMap end
    h.log("subs12 = " + subs12.formatted_string())
    h.assert_true(subs12.formatted_string() == "0b_00000010_00000000_00000000")

    h.log("Low > high: [42, 26)")
    let subs13 = try bs1.get_range(42, 26)? else BitMap end
    h.log("subs13 = " + subs13.formatted_string())
    h.assert_true(subs13.formatted_string() == "0b")

    h.log("Superset out of bounds Low > max: [500, 510)")
    let subs14 = try bs1.get_range(500, 510)? else BitMap end
    h.log("subs14 = " + subs14.formatted_string())
    h.assert_true(subs14.is_empty())
    h.assert_true(subs14.formatted_string() == "0b")

    h.log("Cross 2 array items (to < max): [60, 85)")
    let subs15 = try bs1.get_range(60, 85)? else BitMap end
    h.log("subs15 = " + subs15.formatted_string())
    h.assert_true(subs15.formatted_string() == "0b_00011111_11111111_11111111_11110000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
    h.assert_true(subs15.cardinality() == 25)

    h.log("Superset cross 2 array items (to > max): [60, 185)")
    let subs16 = try bs1.get_range(60, 185)? else BitMap end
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
        let subs = try subs41.get_range(i, j)? else BitMap end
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
      if (counter % 8) == 0 then
        s = (if v then "1" else "0" end) + (if counter != 0 then "_" else "" end) + s
      else
        s = (if v then "1" else "0" end) + s
      end
      counter = counter + 1
    end
    s = "0b_" + s
    h.log("counter = " + counter.string())
    h.assert_true(s == bs1.string())
    h.log("bs1 = " + bs1.string())
    h.log("s   = " + s)

    for v in bs1.values(where forward = false, leading_0 = true) do
      counter = counter - 1
    end
    h.log("counter = " + counter.string())
    h.assert_true(counter == 0)


class iso _TestAlgebra is UnitTest
  """
  Boolean algebra.
  """
  fun name(): String =>
    "bits/bitmap/Boolean algebra"

  fun apply(h: TestHelper) =>
    h.log("Boolean algebra")
    let rand = Rand(Time.millis())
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

