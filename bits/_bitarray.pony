use "debug"

use "../stdlib/algorithms"
use "../stdlib/assert"

class ref _BitArray
  """
  A `_BitArray` is one of the types of containers used by `BitSet`.

  `_BitArray` stores encoding set bits as `U16` entries in the `_bits` array.
  A `BitSet` container stores bits of the interval `[N, M)` with a width of 2^16.
  The `BitArray` is used when the number of bits in that interval is less than
  4096 (2^12). When this condition is verified, it is more efficient from the
  storage point of view to keep the index of the `true` bits in an array.

  Limited to maximum 4096 entries. When this limit is exceeded, meaning that the
  set of `true` bits is becoming dense, the container data structure is converted
  from `_BitArray` to a more storage efficient data structure.
  """
  let _base: USize
    """
    The base index of the interval `[N, M)` that the `BitArray` uses to store
    bits. So the bits in `_bits` are from interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """
    
  embed _bits: Array[U16]
    """
    The array that contains the indices of the sparse set of bits.
    """

  new ref create(base: USize) =>
    """
    Create an empty `_BitArray` to store bits in the interval
    `[2^16 * base, 2^16 * (base + 1))`.

    Subsequent bit operations on this `_BitArray` must be with indices having
    the same base else an error is raised.
    """
    _base = base
    _bits = Array[U16].create()

  fun _ensure(index: USize) =>
    """
    Checks that `_BitArray` contracts are respected:
    * A new bit `index` that we access through the `_BitArray` must be in the
    open interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """
    try
      Assert((index >= _Bits.get_index(_base, 0)) and
             (index < _Bits.get_index(_base + 1, 0)),
            "[_BitArray._ensure] Can't access bit with index " + index.string() +
            " in _BitArray interval [" + _Bits.get_index(_base, 0).string() + ", " +
            _Bits.get_index(_base + 1, 0).string() + "). Check the code...",
            true)?
    end

  fun _values(): Iterator[U16] =>
    """
    Iterator over the elements of the bits container (`_bits` array).
    """
    _bits.values()


  fun get_base(): USize =>
    """
    Get the base of interval `[2^16 * _base, 2^16 * (_base + 1))` that is used
    to store the bits.
    """
    _base

  fun size(): USize =>
    """
    Get the number of bits stored in the `_BitArray`. Can be checked to see if
    the `_BitArray` is becoming over capacity. In the case of a `_BitArray`,
    the size is also the cardinality.
    """
    _bits.size()
  
  fun cardinality(): USize =>
    """
    Get the number of bits set in the `_BitArray`. In this type of container,
    this is also the size of the array.
    """
    _bits.size()

  fun is_empty(): Bool =>
    """
    Check if the `_BitArray` has any bits set and return `true` if empty.
    """
    _bits.size() == 0

  fun ref set(index: USize): Bool =>
    """
    Set the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitArray`.
    """
    _ensure(index)
    let rel_index = _Bits.get_rel_index(index)
    match BinarySearch.apply[U16, U16](rel_index, _bits, {(x: U16): U16 => x})
    | (let loc: USize, true) => true
    | (let loc: USize, _) =>
      try
        // TODO: We must check capacity in case we need to convert data structure
        _bits.insert(loc, rel_index)?
      end
      false
    end

  fun ref flip(index: USize): Bool =>
    """
    Flip the value of the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitArray`.
    """
    _ensure(index)
    let rel_index = _Bits.get_rel_index(index)
    match BinarySearch.apply[U16, U16](rel_index, _bits, {(x: U16): U16 => x})
    | (let loc: USize, false) =>
      try
        // TODO: We must check capacity in case we need to convert data structure
        _bits.insert(loc, rel_index)?
      end
      false
    | (let loc: USize, _) =>
      try
        _bits.delete(loc)?
      end
      true
    end

  fun ref unset(index: USize): Bool =>
    """
    Clear the value of the bit at `index`. Returns the previous value of the bit.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitArray`.
    """
    _ensure(index)
    let rel_index = _Bits.get_rel_index(index)
    match BinarySearch.apply[U16, U16](rel_index, _bits, {(x: U16): U16 => x})
    | (let loc: USize, false) => true
    | (let loc: USize, _) =>
      try
        _bits.delete(loc)?
      end
      false
    end

  fun apply(index: USize): Bool =>
    """
    Returns true if the entry was found, false otherwise.
    
    Note that `index` is the absolute index in the set and not the relative index
    to `_base` in the `_BitArray`.
    """
    _ensure(index)
    let rel_index = _Bits.get_rel_index(index)
    (let _, let found) = BinarySearch.apply[U16, U16](rel_index, _bits, {(x: U16): U16 => x})
    found

  fun ref set_range(from: USize, to: USize) =>
    """
    Set all bits in the open range `[from, to)`.

    Uses a single merge pass over the existing sorted array and the range,
    producing a new sorted array in O(n + m) instead of O(m * n).
    """
    if from >= to then return end
    _ensure(from)
    _ensure(to - 1)
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from: USize = from - base_offset
    let rel_to: USize = to - base_offset

    let result = Array[U16](_bits.size() + (rel_to - rel_from))
    var i: USize = 0
    var r: USize = rel_from

    while (i < _bits.size()) and (r < rel_to) do
      try
        let existing = _bits(i)?.usize()
        if existing < r then
          result.push(existing.u16())
          i = i + 1
        elseif existing == r then
          result.push(existing.u16())
          i = i + 1
          r = r + 1
        else
          result.push(r.u16())
          r = r + 1
        end
      end
    end
    while i < _bits.size() do
      try result.push(_bits(i)?) end
      i = i + 1
    end
    while r < rel_to do
      result.push(r.u16())
      r = r + 1
    end

    _bits.clear()
    for v in result.values() do
      _bits.push(v)
    end

  fun ref unset_range(from: USize, to: USize) =>
    """
    Clear all bits in the open range `[from, to)`.

    Two binary searches locate the slice of elements within the range, then a
    new array is built skipping that slice. O(log n + n) instead of O(m * n).
    """
    if from >= to then return end
    if _bits.size() == 0 then return end
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from = (from - base_offset).u16()
    let rel_to: USize = to - base_offset

    (let start_loc, _) = BinarySearch.apply[U16, U16](rel_from, _bits,
      {(x: U16): U16 => x})

    let end_loc = if rel_to > U16.max_value().usize() then
      _bits.size()
    else
      (let loc, _) = BinarySearch.apply[U16, U16](rel_to.u16(), _bits,
        {(x: U16): U16 => x})
      loc
    end

    if start_loc >= end_loc then return end

    let result = Array[U16](_bits.size() - (end_loc - start_loc))
    var i: USize = 0
    while i < start_loc do
      try result.push(_bits(i)?) end
      i = i + 1
    end
    i = end_loc
    while i < _bits.size() do
      try result.push(_bits(i)?) end
      i = i + 1
    end

    _bits.clear()
    for v in result.values() do
      _bits.push(v)
    end

  fun ref flip_range(from: USize, to: USize) =>
    """
    Flip all bits in the open range `[from, to)`.

    Uses a single merge pass: elements present in both the array and the range
    are removed; range values absent from the array are inserted. O(n + m)
    instead of O(m * n).
    """
    if from >= to then return end
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from: USize = from - base_offset
    let rel_to: USize = to - base_offset

    let result = Array[U16](_bits.size() + (rel_to - rel_from))
    var i: USize = 0
    var r: USize = rel_from

    while (i < _bits.size()) and (r < rel_to) do
      try
        let existing = _bits(i)?.usize()
        if existing < r then
          result.push(existing.u16())
          i = i + 1
        elseif existing == r then
          // Present in both: flip removes it
          i = i + 1
          r = r + 1
        else
          // In range but not in array: flip adds it
          result.push(r.u16())
          r = r + 1
        end
      end
    end
    while i < _bits.size() do
      try result.push(_bits(i)?) end
      i = i + 1
    end
    while r < rel_to do
      result.push(r.u16())
      r = r + 1
    end

    _bits.clear()
    for v in result.values() do
      _bits.push(v)
    end

  fun keys(): Iterator[USize] =>
    """
    Iterates over all the indices of the bits stored in the `_BitArray`. As we
    store the indices of these bits in the array, in fact iterates over all
    array's values.
    """
    _BitArrayKeyIterator(this)


class _BitArrayKeyIterator is Iterator[USize]
  """
  The `_BitArrayKeyIterator` iterates over the indices of the bits set.
  """

  let _it: Iterator[U16]
    """
    The `Iterator` the `_BitArrayKeyIterator` iterates over.
    """

  let _base: USize
    """
    The base of the `_BitArray` we iterates on.
    """

  new create(bs: _BitArray box) =>
    """
    Creates a new `_BitArrayKeyIterator` on the given `bs` `_BitArray`.
    """
    _it = bs._values()
    _base = bs.get_base()

  fun ref has_next(): Bool =>
    """
    Test is another bit element is available in the iterator.
    """
    _it.has_next()

  fun ref next(): USize ? =>
    """
    Get the value of the next bit element, calculated from the base of the
    `_BitArray`.
    """
    let v = _it.next()?
    _Bits.get_index(_base, v)
