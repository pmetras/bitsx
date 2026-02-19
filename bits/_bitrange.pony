use "debug"
use "format"
use "collections"

use "../stdlib/assert"

class _BitRange
  """
  A `_BitRange` is a `BitMap` whose bits indices belongs to a fixed open interval
  `[2^16 * base, 2^16 * (base + 1))`. The `base` is the key identifier of the
  `_BitRange` used in a `BitSet`.

  The size of the `_BitMap` is fixed and small enough to fit in a CPU cache.
  Because of that, it's a fatal bug to try to set or read a bit whose index is
  outside of the creation interval. Note that the interval is open and that
  `2^16 * (base + 1)` does not belongs to the `_BitMap`.
  """

  let _base: USize
    """
    The base index of the interval `[N, M)` that the `BitRange` uses to store
    bits. So the bits in `_bits` are from interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """

  embed _bits: BitMap
    """
    The real bitmap.
    """
    
  new ref create(base: USize) =>
    """
    Create an empty `_BitRange` to store bits in the interval
    `[2^16 * base, 2^16 * (base + 1))`.

    Subsequent bit operations on this `_BitRange` must be with indices having
    the same base else an error is raised.
    """
    _base = base
    let low = _Bits.get_index(base, 0)
    let high = _Bits.get_index(base + 1, 0)
    _bits = BitMap.create(low, high)

  fun _ensure(index: USize) =>
    """
    Checks that `_BitRange` contracts are respected:
    * A new bit `index` that we access through the `_BitRange` must be in the
    open interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """
    try
      Assert((index >= _Bits.get_index(_base, 0)) and
             (index < _Bits.get_index(_base + 1, 0)),
            "[_BitRange._ensure] Can't access bit with index " + index.string() +
            " in _BitRange interval [" + _Bits.get_index(_base, 0).string() + ", " +
            _Bits.get_index(_base + 1, 0).string() + "). Check the code...",
            true)?
    end

  fun get_base(): USize =>
    """
    Get the base of interval `[2^16 * _base, 2^16 * (_base + 1))` that is used
    to store the bits.
    """
    _base

  fun size(): USize =>
    """
    Get the number of bits that could be stored in the `_BitRange`.

    It should be equal to `_Bits.bitrange_max_capacity`.
    """
    _bits.size()

  fun cardinality(): USize =>
    """
    Returns the number of bits that are set in the `_BitRange`.
    """
    _bits.cardinality()
  
  fun is_empty(): Bool =>
    """
    Check if the `_BitRange` has any bits set and return `true` when empty.
    """
    _bits.is_empty()

  fun ref set(index: USize): Bool =>
    """
    Set the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitRange`.
    """
    _ensure(index)
    _bits.set(index)

  fun ref flip(index: USize): Bool =>
    """
    Flip the value of the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitRange`.
    """
    _ensure(index)
    _bits.flip(index)

  fun ref unset(index: USize): Bool =>
    """
    Clear the value of the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitRange`.
    """
    _ensure(index)
    _bits.unset(index)

  fun apply(index: USize): Bool =>
    """
    Returns true if the entry was found, false otherwise.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitRange`.
    """
    _ensure(index)
    _bits.apply(index)

  fun ref set_range(from: USize, to: USize) =>
    """
    Set all bits in the open range `[from, to)`.
    """
    _bits.set_range_in_place(from, to)

  fun ref unset_range(from: USize, to: USize) =>
    """
    Clear all bits in the open range `[from, to)`.
    """
    _bits.unset_range_in_place(from, to)

  fun ref flip_range(from: USize, to: USize) =>
    """
    Flip all bits in the open range `[from, to)`.
    """
    _bits.flip_range_in_place(from, to)

  // - Container-level set algebra -----------------------------------------------

  fun op_or(that: _Container box): _Container =>
    """
    Union of this container with `that`.
    """
    let bm = _clone_bitmap()
    match that
    | let ba: _BitArray box => bm.or_in_place(ba._to_bitmap())
    | let br: _BitRange box => bm.or_in_place(br._get_bitmap())
    | let rle: _BitRLE box => bm.or_in_place(rle._to_bitmap())
    end
    _wrap_bitmap(_base, bm)

  fun op_and(that: _Container box): _Container =>
    """
    Intersection of this container with `that`.
    """
    let bm = _clone_bitmap()
    match that
    | let ba: _BitArray box => bm.and_in_place(ba._to_bitmap())
    | let br: _BitRange box => bm.and_in_place(br._get_bitmap())
    | let rle: _BitRLE box => bm.and_in_place(rle._to_bitmap())
    end
    _wrap_bitmap(_base, bm)

  fun op_xor(that: _Container box): _Container =>
    """
    Symmetric difference of this container with `that`.
    """
    let bm = _clone_bitmap()
    match that
    | let ba: _BitArray box => bm.xor_in_place(ba._to_bitmap())
    | let br: _BitRange box => bm.xor_in_place(br._get_bitmap())
    | let rle: _BitRLE box => bm.xor_in_place(rle._to_bitmap())
    end
    _wrap_bitmap(_base, bm)

  fun op_and_not(that: _Container box): _Container =>
    """
    Subtraction: elements in this but not in `that`.
    """
    let bm = _clone_bitmap()
    match that
    | let ba: _BitArray box => bm.and_not_in_place(ba._to_bitmap())
    | let br: _BitRange box => bm.and_not_in_place(br._get_bitmap())
    | let rle: _BitRLE box => bm.and_not_in_place(rle._to_bitmap())
    end
    _wrap_bitmap(_base, bm)

  fun _clone_bitmap(): BitMap ref^ =>
    """
    Create a mutable clone of the underlying bitmap for set algebra operations.
    """
    let low = _Bits.get_index(_base, 0)
    let high = _Bits.get_index(_base + 1, 0)
    let bm = BitMap.create(low, high)
    var i: USize = 0
    while i < _bits._size() do
      bm._set_item(i, _bits._get_item(i))
      i = i + 1
    end
    bm

  fun _wrap_bitmap(base: USize, bm: BitMap ref): _Container =>
    """
    Wrap a `BitMap` result in the appropriate container type based on
    cardinality.
    """
    let card = bm.cardinality()
    if card < _Bits.bitarray_max_capacity() then
      let result = _BitArray.create(base)
      for k in bm.keys() do
        result.set(k)
      end
      result
    else
      let br = _BitRange.create(base)
      var i: USize = 0
      while i < bm._size() do
        br._bits._set_item(i, bm._get_item(i))
        i = i + 1
      end
      br
    end

  fun clone(): _BitRange ref^ =>
    """
    Create a deep copy of this `_BitRange` with the same base and bitmap.
    """
    let twin = _BitRange.create(_base)
    // Copy all U64 words from the source bitmap into the twin
    var i: USize = 0
    while i < _bits._size() do
      twin._bits._set_item(i, _bits._get_item(i))
      i = i + 1
    end
    twin

  fun _get_bitmap(): this->BitMap =>
    """
    Package-private accessor for the underlying `BitMap`. Used by container-level
    set algebra operations.
    """
    _bits

  fun keys(): Iterator[USize] =>
    """
    Iterates over all bits set in the `_BitRange`.
    """
    _bits.keys()