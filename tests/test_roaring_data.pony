use "pony_test"
use "files"
use "collections"

use "../collectionsx"
use "../bitsx"

primitive RoaringDataTests is TestList
  fun tag tests(test: PonyTest) =>
    test(_TestRoaring32DataWithoutRuns)
    test(_TestRoaring32DataWithRuns)
    test(_TestRoaring64Data)
    test(_TestRoaring64PortableData)

class iso _TestRoaring32DataWithoutRuns is UnitTest
  fun name(): String => "roaring/32/DataWithoutRuns"

  fun apply(h: TestHelper) =>
    let expected = _RoaringDataHelpers.make_32bit_expected()
    _RoaringDataHelpers.verify_file(h, "tests/testdata/bitmapwithoutruns.roaring", expected, true)

class iso _TestRoaring32DataWithRuns is UnitTest
  fun name(): String => "roaring/32/DataWithRuns"

  fun apply(h: TestHelper) =>
    let expected = _RoaringDataHelpers.make_32bit_expected()
    _RoaringDataHelpers.verify_file(h, "tests/testdata/bitmapwithruns.roaring", expected, true)

class iso _TestRoaring64Data is UnitTest
  fun name(): String => "roaring/64/Data"

  fun apply(h: TestHelper) =>
    let expected = _RoaringDataHelpers.make_64bit_expected()
    _RoaringDataHelpers.verify_file(h, "tests/testdata64/bitmap64.roaring", expected, false)

class iso _TestRoaring64PortableData is UnitTest
  fun name(): String => "roaring/64/PortableData"

  fun apply(h: TestHelper) =>
    let expected = _RoaringDataHelpers.make_64bit_portable_expected()
    _RoaringDataHelpers.verify_file(h, "tests/testdata64/portable_bitmap64.roaring", expected, false)

primitive _RoaringDataHelpers
  fun make_32bit_expected(): BitSet =>
    let bs = BitSet.create()
    for k in Range(0, 100_000, 1_000) do
      bs.set(k)
    end
    for k in Range(100_000, 200_000) do
      bs.set(3 * k)
    end
    for k in Range(700_000, 800_000) do
      bs.set(k)
    end
    bs

  fun make_64bit_expected(): BitSet =>
    let bs = BitSet.create()
    // Step 1: Set one out of every two values in [0, 2^16)
    for i in Range(0, 65536, 2) do
      bs.set(i)
    end

    // Step 2: Set all values in [2^32, 2^32 + 1,000,000)
    let start: USize = 1 << 32
    let end_val: USize = start + 1_000_000
    bs.set_range(start, end_val)

    // Step 3: Set the value 2^48
    bs.set(1 << 48)
    bs

  fun make_64bit_portable_expected(): BitSet =>
    let bs = BitSet.create()
    for i in Range(0, 2) do
      let base: USize = i << 32
      // Range container (closed range in C)
      bs.set_range(base or 0x00000, (base or 0x09000) + 1)
      bs.set_range(base or 0x0A000, (base or 0x10000) + 1)
      // Array container
      bs.set(base or 0x20000)
      bs.set(base or 0x20005)
      // Bitmap container
      for j in Range(0, 0x10000, 2) do
        bs.set((base or 0x80000) + j)
      end
    end
    bs

  fun verify_file(h: TestHelper, path: String, expected: BitSet, is32: Bool) =>
    let auth = FileAuth(h.env.root)
    let fp = FilePath(auth, path)
    match OpenFile(fp)
    | let file: File =>
      let data = file.read(file.size())
      file.dispose()
      try
        let bs = if is32 then
          Roaring32Serializer.from_bytes(consume data)?
        else
          Roaring64Serializer.from_bytes(consume data)?
        end
        
        h.assert_eq[USize](expected.cardinality(), bs.cardinality())
        // Detailed check if cardinality matches
        if expected.cardinality() == bs.cardinality() then
          h.assert_true(expected.eq(bs))
        end
      else
        h.fail("Failed to deserialize " + path)
      end
    else
      h.fail("Could not open file: " + path)
    end
