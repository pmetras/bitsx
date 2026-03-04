// Tests for _BitRLE container integration with BitSet.
// Since _BitRLE is package-private, these tests exercise RLE behavior
// through the public BitSet API using large ranges and set algebra.

use "pony_test"
use "collections"

use "../bitsx"


primitive PrivateBitRLETests
  """
  Tests for _BitRLE container behavior through the public BitSet API.
  """
  fun tests(test: PonyTest) =>
    test(_TestBitSetLargeRanges)
    test(_TestBitSetRangeSetAlgebra)
    test(_TestBitSetRangeClone)
    test(_TestBitSetRangePredicates)
    test(_TestBitSetCrossContainerRanges)


class iso _TestBitSetLargeRanges is UnitTest
  """
  Test large range operations that exercise dense containers.
  """
  fun name(): String => "bits/bitrle/Large ranges"

  fun apply(h: TestHelper) =>
    // Large single-container range
    let bs = BitSet
    bs.set_range(0, 10000)
    h.assert_true(bs.size() == 10000,
      "expected 10000 got " + bs.size().string())
    h.assert_true(bs.contains(0))
    h.assert_true(bs.contains(5000))
    h.assert_true(bs.contains(9999))
    h.assert_false(bs.contains(10000))

    // Unset middle range
    bs.unset_range(2000, 8000)
    h.assert_true(bs.size() == 4000,
      "after unset: expected 4000 got " + bs.size().string())
    for i in Range(0, 2000) do
      h.assert_true(bs.contains(i))
    end
    for i in Range(2000, 8000) do
      h.assert_false(bs.contains(i))
    end
    for i in Range(8000, 10000) do
      h.assert_true(bs.contains(i))
    end

    // Flip range
    let bs2 = BitSet
    bs2.set_range(0, 100)
    bs2.flip_range(50, 150)
    // [0,50) still set, [50,100) flipped off, [100,150) flipped on
    h.assert_true(bs2.size() == 100)
    for i in Range(0, 50) do
      h.assert_true(bs2.contains(i))
    end
    for i in Range(50, 100) do
      h.assert_false(bs2.contains(i))
    end
    for i in Range(100, 150) do
      h.assert_true(bs2.contains(i))
    end


class iso _TestBitSetRangeSetAlgebra is UnitTest
  """
  Test set algebra with large ranges.
  """
  fun name(): String => "bits/bitrle/Range set algebra"

  fun apply(h: TestHelper) =>
    let a = BitSet
    a.set_range(0, 10000)
    let b = BitSet
    b.set_range(5000, 15000)

    // Union
    let union_ab = a.op_or(b)
    h.assert_true(union_ab.size() == 15000,
      "union: expected 15000 got " + union_ab.size().string())

    // Intersection
    let inter_ab = a.op_and(b)
    h.assert_true(inter_ab.size() == 5000,
      "intersection: expected 5000 got " + inter_ab.size().string())
    for i in Range(5000, 10000) do
      h.assert_true(inter_ab.contains(i))
    end

    // Symmetric difference
    let xor_ab = a.op_xor(b)
    h.assert_true(xor_ab.size() == 10000,
      "xor: expected 10000 got " + xor_ab.size().string())
    for i in Range(0, 5000) do
      h.assert_true(xor_ab.contains(i))
    end
    for i in Range(5000, 10000) do
      h.assert_false(xor_ab.contains(i))
    end
    for i in Range(10000, 15000) do
      h.assert_true(xor_ab.contains(i))
    end

    // Subtraction
    let diff_ab = a.without(b)
    h.assert_true(diff_ab.size() == 5000,
      "without: expected 5000 got " + diff_ab.size().string())
    for i in Range(0, 5000) do
      h.assert_true(diff_ab.contains(i))
    end

    // In-place union
    let c = BitSet
    c.set_range(0, 100)
    let d = BitSet
    d.set_range(50, 200)
    c.union(d)
    h.assert_true(c.size() == 200,
      "in-place union: expected 200 got " + c.size().string())

    // In-place intersect
    let e = BitSet
    e.set_range(0, 1000)
    let f = BitSet
    f.set_range(500, 1500)
    e.intersect(f)
    h.assert_true(e.size() == 500,
      "in-place intersect: expected 500 got " + e.size().string())

    // In-place remove
    let g = BitSet
    g.set_range(0, 1000)
    let hh = BitSet
    hh.set_range(200, 800)
    g.remove(hh)
    h.assert_true(g.size() == 400,
      "in-place remove: expected 400 got " + g.size().string())

    // In-place difference
    let ii = BitSet
    ii.set_range(0, 100)
    let jj = BitSet
    jj.set_range(50, 150)
    ii.difference(jj)
    h.assert_true(ii.size() == 100,
      "in-place difference: expected 100 got " + ii.size().string())


class iso _TestBitSetRangeClone is UnitTest
  """
  Test cloning with large ranges.
  """
  fun name(): String => "bits/bitrle/Range clone"

  fun apply(h: TestHelper) =>
    let bs = BitSet
    bs.set_range(0, 10000)
    let cloned = bs.clone()
    h.assert_true(cloned.size() == 10000)
    h.assert_true(bs.eq(cloned))

    // Mutating original doesn't affect clone
    bs.unset_range(0, 5000)
    h.assert_true(cloned.size() == 10000)
    h.assert_true(cloned.contains(0))
    h.assert_true(cloned.contains(4999))

    // Mutating clone doesn't affect original
    cloned.set(99999)
    h.assert_false(bs.contains(99999))


class iso _TestBitSetRangePredicates is UnitTest
  """
  Test predicates with large ranges.
  """
  fun name(): String => "bits/bitrle/Range predicates"

  fun apply(h: TestHelper) =>
    let a = BitSet
    a.set_range(0, 1000)
    let b = BitSet
    b.set_range(0, 2000)

    h.assert_true(a.le(b), "[0,1000) <= [0,2000)")
    h.assert_true(a.lt(b), "[0,1000) < [0,2000)")
    h.assert_true(b.ge(a), "[0,2000) >= [0,1000)")
    h.assert_true(b.gt(a), "[0,2000) > [0,1000)")
    h.assert_true(a.intersects(b))

    let c = BitSet
    c.set_range(2000, 3000)
    h.assert_false(a.intersects(c), "[0,1000) disjoint from [2000,3000)")


class iso _TestBitSetCrossContainerRanges is UnitTest
  """
  Test ranges spanning multiple containers (each 2^16 = 65536 bits).
  """
  fun name(): String => "bits/bitrle/Cross-container ranges"

  fun apply(h: TestHelper) =>
    // Range spanning 3 containers
    let bs = BitSet
    bs.set_range(60000, 140000)
    let expected: USize = 140000 - 60000
    h.assert_true(bs.size() == expected,
      "expected " + expected.string() + " got " + bs.size().string())

    h.assert_false(bs.contains(59999))
    h.assert_true(bs.contains(60000))
    h.assert_true(bs.contains(65535))
    h.assert_true(bs.contains(65536))
    h.assert_true(bs.contains(100000))
    h.assert_true(bs.contains(131071))
    h.assert_true(bs.contains(131072))
    h.assert_true(bs.contains(139999))
    h.assert_false(bs.contains(140000))

    // Set algebra on cross-container ranges
    let bs2 = BitSet
    bs2.set_range(100000, 200000)
    let inter = bs.op_and(bs2)
    h.assert_true(inter.size() == 40000,
      "cross-container intersection: expected 40000 got " + inter.size().string())

    // Iterator should yield correct count
    var count: USize = 0
    for k in bs.keys() do count = count + 1 end
    h.assert_true(count == expected,
      "iterator count: expected " + expected.string() + " got " + count.string())
