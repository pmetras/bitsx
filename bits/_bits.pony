
use "debug"

primitive _Bits 
  """
  Primitive for having a single source of truth.

  Constants to change the behaviour of the `BitSet` containers.
  """

  fun get_base(index: USize): USize =>
    """
    Truncate an absolute bit `index` to get the base of the interval
    `[2^16 * base, 2^16 * (base + 1))` of the container that stores the bit with
    that index.
    """
    // We could just mask the index as its bitwidth (`USize.bitwidth()`) is the same
    // as the result. But it's nicer to have small numbers that are the same in
    // 32 and 64 bits.
    USize.max_value() and (index >> 16).usize()


  fun get_rel_index(index: USize): U16 =>
    """
    Truncate an absolute bit `index` to get the relative index to use to access
    the internal array of `_BitArray`.
    """
    // Could probably be simplified to index.u16() but Pony documentation is
    // inexistant.
    (USize(0x0000_FFFF) and index).u16()


  fun get_index(base: USize, rel_index: U16): USize =>
    """
    Construct the absolute index of a bit from its `base` and relative index
    `rel_index`.
    """
    (base << 16) or rel_index.usize()


  fun bitarray_max_capacity(): USize =>
    """
    What is the maximum capacity of a `_BitArray` before it needs to be
    restructured?
    """
    (1 << 12) - 1


  fun bitarray_min_capacity(): USize =>
    """
    What is the minimum capacity of a `_BitArray` before it needs to be
    restructured?
    """
    0


  fun bitrange_max_capacity(): USize =>
    """
    What is the maximum capacity of a `_BitRange` before it needs to be
    restructured?
    """
    1 << 16


  fun bitrange_min_capacity(): USize =>
    """
    What is the minimum capacity of a `_BitRange` before it needs to be
    restructured?
    """
    1 << 12


  fun bitrle_max_runs(): USize =>
    """
    Maximum number of runs for a `_BitRLE` container before it should be
    converted to a `_BitRange`. At 4 bytes per run, 2047 runs = 8188 bytes,
    just under the 8192-bytes bitmap threshold.
    """
    2047
