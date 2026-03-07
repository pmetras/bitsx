// Tests for `BitSet` implementation.

use "pony_test"
use "collections"

use "../bitsx"


primitive PrivateBitSetTests
  """
  Tests for BitSet: individual ops, range ops, iteration, set algebra,
  predicates, cloning, and container restructuring edge cases.
  """
  fun tests(test: PonyTest) =>
    test(_TestBitSetEmpty)
    test(_TestBitSetSingleBit)
    test(_TestBitSetContainerBoundaries)
    test(_TestBitSetRangeOps)
    test(_TestBitSetRangeEdgeCases)
    test(_TestBitSetIterator)
    test(_TestBitSetClone)
    test(_TestBitSetSetAlgebraInPlace)
    test(_TestBitSetSetAlgebraCopying)
    test(_TestBitSetPredicates)
    test(_TestBitSetRestructuring)
    test(_TestBitSetGetRange)
    test(_TestBitSetFullIntervalRange)


class iso _TestBitSetEmpty is UnitTest
  """
  Operations on an empty BitSet.
  """
  fun name(): String => "bits/bitset/Empty BitSet"

  fun apply(h: TestHelper) =>
    let bs = BitSet

    h.assert_true(bs.is_empty())
    h.assert_true(bs.size() == 0)
    h.assert_true(bs.cardinality() == 0)

    // apply / contains on empty set
    h.assert_false(bs.apply(0))
    h.assert_false(bs.apply(100))
    h.assert_false(bs.apply(65536))
    h.assert_false(bs.contains(0))

    // Unset on empty set returns true (bit was not present)
    h.assert_true(bs.unset(42))
    h.assert_true(bs.is_empty())

    // Iterator on empty set
    var count: USize = 0
    for k in bs.keys() do count = count + 1 end
    h.assert_true(count == 0)
    for k in bs.keys(false) do count = count + 1 end
    h.assert_true(count == 0)

    // Range operations on empty set
    bs.set_range(10, 10)  // empty range
    h.assert_true(bs.is_empty())
    bs.set_range(20, 15)  // from > to
    h.assert_true(bs.is_empty())
    bs.unset_range(0, 100)
    h.assert_true(bs.is_empty())
    bs.flip_range(5, 5)
    h.assert_true(bs.is_empty())

    // Clear on empty set
    bs.clear()
    h.assert_true(bs.is_empty())


class iso _TestBitSetSingleBit is UnitTest
  """
  Set, unset, flip, apply on individual bits.
  """
  fun name(): String => "bits/bitset/Single bit operations"

  fun apply(h: TestHelper) =>
    let bs = BitSet

    // Set bit 0
    h.assert_false(bs.set(0), "set(0) should return false (was not present)")
    h.assert_true(bs.contains(0))
    h.assert_true(bs.apply(0))
    h.assert_true(bs.size() == 1)

    // Set same bit again
    h.assert_true(bs.set(0), "set(0) again should return true (was present)")
    h.assert_true(bs.size() == 1)

    // Flip bit 0 (was true -> false)
    h.assert_true(bs.flip(0), "flip(0) should return true (was present)")
    h.assert_false(bs.contains(0))
    h.assert_true(bs.is_empty())

    // Flip bit 0 again (was false -> true)
    h.assert_false(bs.flip(0), "flip(0) should return false (was not present)")
    h.assert_true(bs.contains(0))
    h.assert_true(bs.size() == 1)

    // Unset bit 0
    h.assert_false(bs.unset(0), "unset(0) should return false (was present)")
    h.assert_false(bs.contains(0))
    h.assert_true(bs.is_empty())

    // Unset on already-absent bit
    h.assert_true(bs.unset(0), "unset(0) should return true (was not present)")

    // Set a large index
    bs.set(1_000_000)
    h.assert_true(bs.contains(1_000_000))
    h.assert_false(bs.contains(999_999))
    h.assert_true(bs.size() == 1)


class iso _TestBitSetContainerBoundaries is UnitTest
  """
  Test bits at container boundaries (2^16 intervals).
  """
  fun name(): String => "bits/bitset/Container boundaries"

  fun apply(h: TestHelper) =>
    let bs = BitSet

    // Last bit of first container (base 0)
    let last_in_first: USize = 65535
    // First bit of second container (base 1)
    let first_in_second: USize = 65536

    bs.set(last_in_first)
    bs.set(first_in_second)
    h.assert_true(bs.contains(last_in_first))
    h.assert_true(bs.contains(first_in_second))
    h.assert_true(bs.size() == 2)

    // Adjacent bits should not affect each other
    h.assert_false(bs.contains(65534))
    h.assert_false(bs.contains(65537))

    // Set bits in a third container
    let third_base: USize = 131072  // 2 * 65536
    bs.set(third_base)
    bs.set(third_base + 100)
    h.assert_true(bs.size() == 4)
    h.assert_true(bs.contains(third_base))
    h.assert_true(bs.contains(third_base + 100))

    // Unset across containers
    bs.unset(last_in_first)
    h.assert_false(bs.contains(last_in_first))
    h.assert_true(bs.contains(first_in_second))
    h.assert_true(bs.size() == 3)

    // Bit 0
    bs.set(0)
    h.assert_true(bs.contains(0))


class iso _TestBitSetRangeOps is UnitTest
  """
  Test set_range, unset_range, flip_range.
  """
  fun name(): String => "bits/bitset/Range operations"

  fun apply(h: TestHelper) =>
    // set_range within single container
    let bs1 = BitSet
    bs1.set_range(10, 20)
    h.assert_true(bs1.size() == 10)
    for i in Range(10, 20) do
      h.assert_true(bs1.contains(i))
    end
    h.assert_false(bs1.contains(9))
    h.assert_false(bs1.contains(20))

    // set_range crossing container boundary
    let bs2 = BitSet
    bs2.set_range(65530, 65542)
    h.assert_true(bs2.size() == 12)
    for i in Range(65530, 65542) do
      h.assert_true(bs2.contains(i), "bit " + i.string() + " should be set")
    end
    h.assert_false(bs2.contains(65529))
    h.assert_false(bs2.contains(65542))

    // unset_range
    let bs3 = BitSet
    bs3.set_range(0, 100)
    h.assert_true(bs3.size() == 100)
    bs3.unset_range(20, 80)
    h.assert_true(bs3.size() == 40)
    for i in Range(0, 20) do
      h.assert_true(bs3.contains(i))
    end
    for i in Range(20, 80) do
      h.assert_false(bs3.contains(i))
    end
    for i in Range(80, 100) do
      h.assert_true(bs3.contains(i))
    end

    // unset_range crossing container boundary
    let bs4 = BitSet
    bs4.set_range(65520, 65560)
    h.assert_true(bs4.size() == 40)
    bs4.unset_range(65530, 65550)
    h.assert_true(bs4.size() == 20)

    // flip_range on empty = set_range
    let bs5 = BitSet
    bs5.flip_range(50, 60)
    h.assert_true(bs5.size() == 10)
    for i in Range(50, 60) do
      h.assert_true(bs5.contains(i))
    end

    // flip_range double flip = identity
    bs5.flip_range(50, 60)
    h.assert_true(bs5.is_empty())

    // flip_range partial overlap
    let bs6 = BitSet
    bs6.set_range(0, 20)
    bs6.flip_range(10, 30)
    // [0,10) still set, [10,20) flipped off, [20,30) flipped on
    h.assert_true(bs6.size() == 20)
    for i in Range(0, 10) do
      h.assert_true(bs6.contains(i))
    end
    for i in Range(10, 20) do
      h.assert_false(bs6.contains(i))
    end
    for i in Range(20, 30) do
      h.assert_true(bs6.contains(i))
    end


class iso _TestBitSetRangeEdgeCases is UnitTest
  """
  Edge cases for range operations: empty ranges, single-element ranges,
  cross-container ranges spanning 3+ containers.
  """
  fun name(): String => "bits/bitset/Range edge cases"

  fun apply(h: TestHelper) =>
    // Single-element range
    let bs1 = BitSet
    bs1.set_range(42, 43)
    h.assert_true(bs1.size() == 1)
    h.assert_true(bs1.contains(42))

    // Range spanning 3 containers: [65530, 131080)
    // Container 0: [65530, 65536), Container 1: [65536, 131072), Container 2: [131072, 131080)
    let bs2 = BitSet
    bs2.set_range(65530, 131080)
    let expected_size: USize = 131080 - 65530
    h.assert_true(bs2.size() == expected_size,
      "Expected " + expected_size.string() + " but got " + bs2.size().string())

    // Verify boundaries
    h.assert_false(bs2.contains(65529))
    h.assert_true(bs2.contains(65530))
    h.assert_true(bs2.contains(65535))
    h.assert_true(bs2.contains(65536))
    h.assert_true(bs2.contains(131071))
    h.assert_true(bs2.contains(131072))
    h.assert_true(bs2.contains(131079))
    h.assert_false(bs2.contains(131080))

    // unset_range spanning 3 containers
    bs2.unset_range(65530, 131080)
    h.assert_true(bs2.is_empty())

    // set_range then unset_range at container start boundary
    let bs3 = BitSet
    bs3.set_range(65536, 65546)
    h.assert_true(bs3.size() == 10)
    bs3.unset_range(65536, 65541)
    h.assert_true(bs3.size() == 5)

    // flip_range crossing 2 containers
    let bs4 = BitSet
    bs4.set_range(65530, 65540)
    bs4.flip_range(65534, 65538)
    // [65530,65534) set, [65534,65538) flipped off, [65538,65540) set
    h.assert_true(bs4.size() == 6)
    h.assert_true(bs4.contains(65530))
    h.assert_false(bs4.contains(65535))
    h.assert_true(bs4.contains(65539))


class iso _TestBitSetIterator is UnitTest
  """
  Test forward and backward iteration.
  """
  fun name(): String => "bits/bitset/Iterator"

  fun apply(h: TestHelper) =>
    // Single container, few elements
    let bs1 = BitSet
    let indices: Array[USize] = [as USize: 5; 10; 100; 500; 1000]
    for idx in indices.values() do bs1.set(idx) end

    let fwd = Array[USize]
    for k in bs1.keys() do fwd.push(k) end
    h.assert_true(fwd.size() == 5)
    // Check ascending order
    try
      h.assert_true(fwd(0)? == 5)
      h.assert_true(fwd(1)? == 10)
      h.assert_true(fwd(2)? == 100)
      h.assert_true(fwd(3)? == 500)
      h.assert_true(fwd(4)? == 1000)
    end

    let bwd = Array[USize]
    for k in bs1.keys(false) do bwd.push(k) end
    h.assert_true(bwd.size() == 5)
    // Check descending order
    try
      h.assert_true(bwd(0)? == 1000)
      h.assert_true(bwd(1)? == 500)
      h.assert_true(bwd(2)? == 100)
      h.assert_true(bwd(3)? == 10)
      h.assert_true(bwd(4)? == 5)
    end

    // Multi-container iteration
    let bs2 = BitSet
    bs2.set(10)           // container base 0
    bs2.set(65540)        // container base 1
    bs2.set(131080)       // container base 2

    let fwd2 = Array[USize]
    for k in bs2.keys() do fwd2.push(k) end
    h.assert_true(fwd2.size() == 3)
    try
      h.assert_true(fwd2(0)? == 10)
      h.assert_true(fwd2(1)? == 65540)
      h.assert_true(fwd2(2)? == 131080)
    end

    let bwd2 = Array[USize]
    for k in bs2.keys(false) do bwd2.push(k) end
    h.assert_true(bwd2.size() == 3)
    try
      h.assert_true(bwd2(0)? == 131080)
      h.assert_true(bwd2(1)? == 65540)
      h.assert_true(bwd2(2)? == 10)
    end

    // Iterator counts match cardinality
    let bs3 = BitSet
    bs3.set_range(100, 200)
    var count: USize = 0
    for k in bs3.keys() do count = count + 1 end
    h.assert_true(count == bs3.cardinality())


class iso _TestBitSetClone is UnitTest
  """
  Test cloning.
  """
  fun name(): String => "bits/bitset/Clone"

  fun apply(h: TestHelper) =>
    // Clone empty
    let empty = BitSet
    let empty_clone = empty.clone()
    h.assert_true(empty_clone.is_empty())
    h.assert_true(empty.eq(empty_clone))

    // Clone with data
    let bs = BitSet
    bs.set(0)
    bs.set(42)
    bs.set(65536)
    bs.set(131072)
    let c = bs.clone()
    h.assert_true(bs.eq(c))
    h.assert_true(c.size() == 4)
    h.assert_true(c.contains(0))
    h.assert_true(c.contains(42))
    h.assert_true(c.contains(65536))
    h.assert_true(c.contains(131072))

    // Mutating original doesn't affect clone
    bs.set(99)
    h.assert_false(c.contains(99))
    h.assert_true(c.size() == 4)

    // Clone of a range-populated set
    let bs2 = BitSet
    bs2.set_range(0, 500)
    let c2 = bs2.clone()
    h.assert_true(bs2.eq(c2))
    h.assert_true(c2.size() == 500)


class iso _TestBitSetSetAlgebraInPlace is UnitTest
  """
  Test in-place set algebra: union, intersect, difference, remove.
  """
  fun name(): String => "bits/bitset/Set algebra in-place"

  fun apply(h: TestHelper) =>
    // union
    let a = BitSet
    a.set_range(0, 10)
    let b = BitSet
    b.set_range(5, 15)
    a.union(b)
    h.assert_true(a.size() == 15)
    for i in Range(0, 15) do
      h.assert_true(a.contains(i))
    end

    // union with empty
    let c = BitSet
    c.set_range(0, 5)
    let empty = BitSet
    c.union(empty)
    h.assert_true(c.size() == 5)

    // intersect
    let d = BitSet
    d.set_range(0, 20)
    let e = BitSet
    e.set_range(10, 30)
    d.intersect(e)
    h.assert_true(d.size() == 10)
    for i in Range(10, 20) do
      h.assert_true(d.contains(i))
    end
    for i in Range(0, 10) do
      h.assert_false(d.contains(i))
    end

    // intersect with empty = empty
    let f = BitSet
    f.set_range(0, 10)
    f.intersect(empty)
    h.assert_true(f.is_empty())

    // difference (symmetric)
    let g = BitSet
    g.set_range(0, 10)
    let hh = BitSet
    hh.set_range(5, 15)
    g.difference(hh)
    // g should have [0,5) and [10,15)
    h.assert_true(g.size() == 10)
    for i in Range(0, 5) do
      h.assert_true(g.contains(i))
    end
    for i in Range(5, 10) do
      h.assert_false(g.contains(i))
    end
    for i in Range(10, 15) do
      h.assert_true(g.contains(i))
    end

    // difference with self = empty
    let j = BitSet
    j.set_range(0, 10)
    let j_copy = j.clone()
    j.difference(j_copy)
    h.assert_true(j.is_empty())

    // remove (set subtraction)
    let k = BitSet
    k.set_range(0, 20)
    let l = BitSet
    l.set_range(5, 15)
    k.remove(l)
    h.assert_true(k.size() == 10)
    for i in Range(0, 5) do
      h.assert_true(k.contains(i))
    end
    for i in Range(5, 15) do
      h.assert_false(k.contains(i))
    end
    for i in Range(15, 20) do
      h.assert_true(k.contains(i))
    end

    // remove with disjoint set = no change
    let m = BitSet
    m.set_range(0, 10)
    let n = BitSet
    n.set_range(100, 110)
    m.remove(n)
    h.assert_true(m.size() == 10)


class iso _TestBitSetSetAlgebraCopying is UnitTest
  """
  Test copying set algebra: op_or, op_and, op_xor, without.
  """
  fun name(): String => "bits/bitset/Set algebra copying"

  fun apply(h: TestHelper) =>
    let a = BitSet
    a.set_range(0, 10)
    let b = BitSet
    b.set_range(5, 15)

    // op_or
    let union_ab = a.op_or(b)
    h.assert_true(union_ab.size() == 15)
    // original unchanged
    h.assert_true(a.size() == 10)

    // op_and
    let inter_ab = a.op_and(b)
    h.assert_true(inter_ab.size() == 5)
    for i in Range(5, 10) do
      h.assert_true(inter_ab.contains(i))
    end

    // op_xor
    let xor_ab = a.op_xor(b)
    h.assert_true(xor_ab.size() == 10)
    for i in Range(0, 5) do
      h.assert_true(xor_ab.contains(i))
    end
    for i in Range(10, 15) do
      h.assert_true(xor_ab.contains(i))
    end

    // without
    let diff_ab = a.without(b)
    h.assert_true(diff_ab.size() == 5)
    for i in Range(0, 5) do
      h.assert_true(diff_ab.contains(i))
    end

    // Cross-container set algebra
    let c = BitSet
    c.set(10)
    c.set(65540)
    let d = BitSet
    d.set(10)
    d.set(131080)

    let cd_and = c.op_and(d)
    h.assert_true(cd_and.size() == 1)
    h.assert_true(cd_and.contains(10))

    let cd_or = c.op_or(d)
    h.assert_true(cd_or.size() == 3)
    h.assert_true(cd_or.contains(10))
    h.assert_true(cd_or.contains(65540))
    h.assert_true(cd_or.contains(131080))

    let cd_xor = c.op_xor(d)
    h.assert_true(cd_xor.size() == 2)
    h.assert_false(cd_xor.contains(10))
    h.assert_true(cd_xor.contains(65540))
    h.assert_true(cd_xor.contains(131080))


class iso _TestBitSetPredicates is UnitTest
  """
  Test eq, ne, le, lt, ge, gt, intersects.
  """
  fun name(): String => "bits/bitset/Predicates"

  fun apply(h: TestHelper) =>
    let empty1 = BitSet
    let empty2 = BitSet

    // Empty sets are equal
    h.assert_true(empty1.eq(empty2))
    h.assert_false(empty1.ne(empty2))

    // le/ge on empty
    h.assert_true(empty1.le(empty2))
    h.assert_true(empty1.ge(empty2))
    h.assert_false(empty1.lt(empty2))
    h.assert_false(empty1.gt(empty2))

    // Non-empty vs empty
    let a = BitSet
    a.set(42)
    h.assert_false(a.eq(empty1))
    h.assert_true(a.ne(empty1))
    h.assert_true(empty1.le(a), "empty <= {42}")
    h.assert_true(empty1.lt(a), "empty < {42}")
    h.assert_false(a.le(empty1))
    h.assert_true(a.ge(empty1))
    h.assert_true(a.gt(empty1))

    // Subset / superset
    let b = BitSet
    b.set_range(0, 10)
    let c = BitSet
    c.set_range(0, 20)
    h.assert_true(b.le(c), "{0..9} <= {0..19}")
    h.assert_true(b.lt(c), "{0..9} < {0..19}")
    h.assert_false(b.ge(c))
    h.assert_false(b.gt(c))
    h.assert_true(c.ge(b))
    h.assert_true(c.gt(b))

    // Equal non-empty sets
    let d = BitSet
    d.set_range(0, 10)
    let e = BitSet
    e.set_range(0, 10)
    h.assert_true(d.eq(e))
    h.assert_true(d.le(e))
    h.assert_true(d.ge(e))
    h.assert_false(d.lt(e))
    h.assert_false(d.gt(e))

    // Incomparable sets (neither is subset of the other)
    let f = BitSet
    f.set(1)
    f.set(2)
    let g = BitSet
    g.set(2)
    g.set(3)
    h.assert_false(f.le(g), "{1,2} not <= {2,3}")
    h.assert_false(g.le(f), "{2,3} not <= {1,2}")
    h.assert_false(f.eq(g))

    // intersects
    h.assert_false(empty1.intersects(empty2))
    h.assert_false(empty1.intersects(a))
    h.assert_false(a.intersects(empty1))
    h.assert_true(f.intersects(g), "{1,2} intersects {2,3}")
    h.assert_true(g.intersects(f))

    // Disjoint sets
    let h1 = BitSet
    h1.set(100)
    let h2 = BitSet
    h2.set(200)
    h.assert_false(h1.intersects(h2), "{100} disjoint from {200}")

    // Disjoint sets in different containers
    let i1 = BitSet
    i1.set(10)
    let i2 = BitSet
    i2.set(65540)
    h.assert_false(i1.intersects(i2))


class iso _TestBitSetRestructuring is UnitTest
  """
  Test that containers convert between _BitArray and _BitRange when
  crossing capacity thresholds.
  """
  fun name(): String => "bits/bitset/Restructuring"

  fun apply(h: TestHelper) =>
    // _BitArray -> _BitRange: conversion fires when cardinality reaches
    // bitarray_max_capacity() = 4095. Keep 4094 bits to stay in _BitArray,
    // then set one more bit to hit the threshold and trigger conversion.
    let bs = BitSet

    // Fill to bitarray_max_capacity - 1 = 4094 bits (still _BitArray)
    bs.set_range(0, 4094)
    h.assert_true(bs.size() == 4094)

    // Setting bit 4094 brings cardinality to 4095 = bitarray_max_capacity,
    // which triggers _restructure to convert _BitArray -> _BitRange.
    bs.set(4094)
    h.assert_true(bs.size() == 4095)
    h.assert_true(bs.contains(4094))

    // Verify all bits are still accessible after restructuring
    for i in Range(0, 4095) do
      h.assert_true(bs.contains(i), "bit " + i.string() + " missing after restructure")
    end

    // _BitRange -> _BitArray: conversion fires when cardinality drops below
    // bitrange_min_capacity() = 4096. Currently at 4095 (< 4096), so unset
    // one bit to get to 4094 and confirm round-trip back to _BitArray works.
    bs.unset(0)
    h.assert_true(bs.size() == 4094)
    // Still should work correctly regardless of internal container type
    h.assert_false(bs.contains(0))
    for i in Range(1, 4095) do
      h.assert_true(bs.contains(i), "bit " + i.string() + " missing after un-restructure")
    end

    // Fill an entire container (65536 bits)
    let bs2 = BitSet
    bs2.set_range(0, 65536)
    h.assert_true(bs2.size() == 65536)

    // Verify a few spots
    h.assert_true(bs2.contains(0))
    h.assert_true(bs2.contains(32768))
    h.assert_true(bs2.contains(65535))

    // Clear them all
    bs2.unset_range(0, 65536)
    h.assert_true(bs2.is_empty())

    // Cross-container restructuring: set range spanning two containers
    // with enough bits to trigger _BitRange in the first container
    let bs3 = BitSet
    bs3.set_range(60000, 70000)
    h.assert_true(bs3.size() == 10000)
    // Container base 0 has bits [60000, 65536) = 5536 bits (> 4095, so _BitRange)
    // Container base 1 has bits [65536, 70000) = 4464 bits (> 4095, so _BitRange)
    for i in Range(60000, 70000) do
      h.assert_true(bs3.contains(i), "bit " + i.string() + " missing in cross-container range")
    end
    h.assert_false(bs3.contains(59999))
    h.assert_false(bs3.contains(70000))


class iso _TestBitSetGetRange is UnitTest
  """
  Tests for BitSet.get_range().
  """
  fun name(): String => "bits/bitset/Get range"

  fun apply(h: TestHelper) =>
    h.log("get_range() with from >= to returns empty")
    let bs0 = BitSet
    bs0.set_range(0, 100)
    h.assert_true(bs0.get_range(50, 50).is_empty())
    h.assert_true(bs0.get_range(60, 50).is_empty())
    h.assert_true(bs0.get_range(0, 0).is_empty())
    h.assert_true(bs0.size() == 100, "original must be unchanged")

    h.log("get_range() on empty BitSet returns empty")
    h.assert_true(BitSet.get_range(10, 20).is_empty())

    h.log("get_range() with no overlap returns empty")
    let bs1 = BitSet
    bs1.set_range(50, 100)
    h.assert_true(bs1.get_range(0, 50).is_empty())
    h.assert_true(bs1.get_range(100, 200).is_empty())

    h.log("get_range() fully inside a single container")
    let bs2 = BitSet
    bs2.set_range(10, 90)
    let r2 = bs2.get_range(20, 60)
    h.assert_true(r2.size() == 40)
    for i in Range(20, 60) do
      h.assert_true(r2.contains(i), "bit " + i.string())
    end
    h.assert_false(r2.contains(19))
    h.assert_false(r2.contains(60))

    h.log("get_range() with exact container boundaries is a full container copy")
    let bs3 = BitSet
    bs3.set_range(0, 65536)
    let r3 = bs3.get_range(0, 65536)
    h.assert_true(r3.size() == 65536)
    h.assert_true(r3.contains(0))
    h.assert_true(r3.contains(65535))

    h.log("get_range() crossing one container boundary")
    let bs4 = BitSet
    bs4.set_range(65530, 65542)
    let r4 = bs4.get_range(65533, 65539)
    h.assert_true(r4.size() == 6)
    for i in Range(65533, 65539) do
      h.assert_true(r4.contains(i), "bit " + i.string())
    end
    h.assert_false(r4.contains(65532))
    h.assert_false(r4.contains(65539))

    h.log("get_range() spanning three containers")
    let bs5 = BitSet
    bs5.set_range(65530, 131080)
    let r5 = bs5.get_range(65534, 131076)
    let expected5: USize = 131076 - 65534
    h.assert_true(r5.size() == expected5,
      "expected " + expected5.string() + " got " + r5.size().string())
    h.assert_false(r5.contains(65533))
    h.assert_true(r5.contains(65534))
    h.assert_true(r5.contains(131075))
    h.assert_false(r5.contains(131076))

    h.log("get_range() does not modify the source")
    let bs6 = BitSet
    bs6.set_range(0, 200)
    let card_before = bs6.size()
    let _ = bs6.get_range(50, 150)
    h.assert_true(bs6.size() == card_before)

    h.log("get_range() with sparse bits")
    let bs7 = BitSet
    bs7.set(10)
    bs7.set(50)
    bs7.set(90)
    let r7 = bs7.get_range(30, 70)
    h.assert_true(r7.size() == 1)
    h.assert_true(r7.contains(50))
    h.assert_false(r7.contains(10))
    h.assert_false(r7.contains(90))

    h.log("get_range() bits at exact from and to-1 boundaries")
    let bs8 = BitSet
    bs8.set(42)
    bs8.set(99)
    let r8 = bs8.get_range(42, 100)
    h.assert_true(r8.size() == 2)
    h.assert_true(r8.contains(42))
    h.assert_true(r8.contains(99))

    h.log("get_range() with bits spanning containers, partial overlap at ends")
    let bs9 = BitSet
    bs9.set_range(60000, 70000)
    let r9 = bs9.get_range(65000, 66000)
    h.assert_true(r9.size() == 1000)
    h.assert_false(r9.contains(64999))
    h.assert_true(r9.contains(65000))
    h.assert_true(r9.contains(65999))
    h.assert_false(r9.contains(66000))

    h.log("get_range() result is independent of the source")
    let bs10 = BitSet
    bs10.set_range(0, 100)
    let r10 = bs10.get_range(20, 80)
    bs10.unset_range(0, 100)
    h.assert_true(r10.size() == 60, "result should be independent of source")


class iso _TestBitSetFullIntervalRange is UnitTest
  """
  Test range operations that end exactly at the 2^16 boundary.
  """
  fun name(): String => "bits/repro/Full interval range"

  fun apply(h: TestHelper) =>
    let boundary: USize = 65536
    
    // Test set_range(0, 65536)
    let bs = BitSet
    bs.set_range(0, boundary)
    
    h.assert_true(bs.contains(0), "Bit 0 should be set")
    h.assert_true(bs.contains(boundary - 1), "Bit 65535 should be set")
    h.assert_true(bs.size() == boundary, "Expected size 65536, got " + bs.size().string())
    
    // Test unset_range(0, 65536)
    bs.unset_range(0, boundary)
    h.assert_true(bs.is_empty(), "BitSet should be empty after unset_range(0, 65536)")
    
    // Test flip_range(0, 65536)
    bs.flip_range(0, boundary)
    h.assert_true(bs.size() == boundary, "Expected size 65536 after flip on empty")
    h.assert_true(bs.contains(boundary - 1), "Bit 65535 should be set after flip")
    
    bs.flip_range(0, boundary)
    h.assert_true(bs.is_empty(), "BitSet should be empty after double flip")
