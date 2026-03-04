// Tests to reproduce potential bugs in range operations at boundaries.

use "pony_test"
use "../collectionsx"

use "../bitsx"

primitive ReproduceBugTests
  fun tests(test: PonyTest) =>
    test(_TestBitSetFullIntervalRange)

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
