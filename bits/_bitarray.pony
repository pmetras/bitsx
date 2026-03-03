use "debug"

use "../stdlib/algorithms"
use "../stdlib/collections"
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
  from `_BitArray` to a more storage efficient data structure when used in the
  `BitSet` data structure. By itself, there is nothing that prevent the `_BitArray`
  to contain temporarily more than 4096 entries.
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

  new ref create(base: USize, len: USize = 0) =>
    """
    Create an empty `_BitArray` to store bits in the interval
    `[2^16 * base, 2^16 * (base + 1))`. Reserve memory for `len` entries.

    Subsequent bit operations on this `_BitArray` must be with indices having
    the same base else an error is raised.
    """
    _base = base
    _bits = Array[U16].create(len)


  fun _ensure(index: USize) =>
    """
    Checks that `_BitArray` contracts are respected:
    * A new bit `index` that we access through the `_BitArray` must be in the
    open interval `[2^16 * _base, 2^16 * (_base + 1))`.
    * The size of the `_BitArray` must be less than `_Bits.bitrange_min_capacity()`.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    ifdef debug then
      try
        Assert((index >= _Bits.get_index(_base, 0)) and
              (index < _Bits.get_index(_base + 1, 0)),
              "[_BitArray._ensure] Can't access bit with index " + index.string() +
              " in _BitArray interval [" + _Bits.get_index(_base, 0).string() + ", " +
              _Bits.get_index(_base + 1, 0).string() + "). Check the code...",
              true)?

        Assert(size() < _Bits.bitrange_min_capacity(),
              "[_BitArray._ensure] The _BitArray is over-capacity and the container" +
              " must be transformed to another type")?
      end
    end


  fun _values(): Iterator[U16] =>
    """
    Iterator over the elements of the bits container (`_bits` array).
    """
    _bits.values()


  fun _get_bits(): this->Array[U16] =>
    """
    Package-private accessor for the internal array of set bits.
    """
    _bits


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


  fun min(): USize ? =>
    """
    Returns the index of the lowest bit set in the `_BitArray`. If empty, raises an error.
    """
    _Bits.get_index(_base, _bits(0)?)


  fun max(): USize ? =>
    """
    Returns the index of the highest bit set in the `_BitArray`. If empty, raises an error.
    """
    _Bits.get_index(_base, _bits(_bits.size() - 1)?)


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
        // TODO: Must we check capacity in case we need to convert data structure?
        // That's already done in the _ensure call but it does not signal that the
        // _BitArray is full.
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
    Returns `true` if the entry was found, `false` otherwise.
    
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
    if from >= to then
      return
    end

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
    _bits.append(result)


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
    _bits.append(result)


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
    _bits.append(result)


  fun ref _push_sorted(v: U16) =>
    """
    Append `v` to the backing array without a binary search. Only valid when
    `v` is greater than or equal to all existing entries, i.e. when the caller
    is inserting values in ascending order from an already-sorted source such
    as a `_BitRLE` run expansion.
    """
    _bits.push(v)


  fun clone_with_base(new_base: USize): _BitArray ref^ =>
    """
    Create a deep copy of this `_BitArray` but with a new base.
    """
    let twin = _BitArray.create(new_base, size())
    twin._get_bits().append(_bits)
    twin


  fun clone(): _BitArray ref^ =>
    """
    Create a deep copy of this `_BitArray` with the same base and bits.
    """
    let twin = _BitArray.create(_base, size())
    twin._bits.append(_bits)
    twin


  fun _to_bitmap(): BitMap ref^ =>
    """
    Convert this sparse `_BitArray` to a dense `BitMap` covering the same
    interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """
    let low = _Bits.get_index(_base, 0)
    let high = _Bits.get_index(_base + 1, 0)
    let bm = BitMap.create(low, high)
    for rel in _bits.values() do
      bm.set(_Bits.get_index(_base, rel))
    end
    bm


  // - Predicates ---------------------------------------------------------------

  fun is_subset(that: _Container box): Bool =>
    """
    Returns `true` if all bits set in `this` container are also set in `that`.
    """
    match that
    | let ba: _BitArray box =>
      // Two-pointer merge on sorted U16 arrays
      if size() > ba.size() then return false end
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            return false
          elseif a == b then
            i = i + 1
            j = j + 1
          else
            j = j + 1
          end
        end
      end
      i == _bits.size()
    | let br: _BitRange box =>
      for rel in _bits.values() do
        if not br(_Bits.get_index(_base, rel)) then
          return false
        end
      end
      true
    | let rle: _BitRLE box =>
      for rel in _bits.values() do
        if not rle(_Bits.get_index(_base, rel)) then
          return false
        end
      end
      true
    end


  fun is_equal(that: _Container box): Bool =>
    """
    Returns `true` if both containers have the same bits set.
    """
    if cardinality() != that.cardinality() then return false end
    match that
    | let ba: _BitArray box =>
      var i: USize = 0
      while i < _bits.size() do
        try
          if _bits(i)? != ba._bits(i)? then return false end
        end
        i = i + 1
      end
      true
    else
      // For other types, since cardinality is the same, subset implies equality
      is_subset(that)
    end


  fun intersects(that: _Container box): Bool =>
    """
    Returns `true` if at least one bit is set in both containers.
    """
    match that
    | let ba: _BitArray box =>
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            i = i + 1
          elseif a > b then
            j = j + 1
          else
            return true
          end
        end
      end
      false
    | let br: _BitRange box =>
      for rel in _bits.values() do
        if br(_Bits.get_index(_base, rel)) then return true end
      end
      false
    | let rle: _BitRLE box =>
      for rel in _bits.values() do
        if rle(_Bits.get_index(_base, rel)) then return true end
      end
      false
    end


  fun invert(): _Container =>
    """
    Flip all bits in the container interval `[2^16 * _base, 2^16 * (_base + 1))`.
    """
    let bm = _to_bitmap()
    bm.not_in_place()
    _wrap_bitmap(bm)


  // - Container-level set algebra -----------------------------------------------

  fun op_or(that: _Container box): _Container =>
    """
    Union of `this` container with `that`. Returns the merged container, choosing
    `_BitArray` or `_BitRange` based on result cardinality.
    """
    match that
    | let ba: _BitArray box =>
      // Merge two sorted U16 arrays (union)
      let result = _BitArray.create(_base, size() + ba.size())
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            result._bits.push(a)
            i = i + 1
          elseif a > b then
            result._bits.push(b)
            j = j + 1
          else
            result._bits.push(a)
            i = i + 1
            j = j + 1
          end
        end
      end
      while i < _bits.size() do
        try
          result._bits.push(_bits(i)?)
          end
          i = i + 1
      end
      while j < ba._bits.size() do
        try
          result._bits.push(ba._bits(j)?)
        end
        j = j + 1
      end
      if result._bits.size() >= _Bits.bitarray_max_capacity() then
        _result_as_bitrange(result)
      else
        result
      end
    | let br: _BitRange box =>
      let bm = _to_bitmap()
      bm.or_in_place(br._get_bitmap())
      _wrap_bitmap(bm)
    | let rle: _BitRLE box =>
      let bm = _to_bitmap()
      bm.or_in_place(rle._to_bitmap())
      _wrap_bitmap(bm)
    end


  fun op_and(that: _Container box): _Container =>
    """
    Intersection of `this` container with `that`. Returns the merged container.
    """
    match that
    | let ba: _BitArray box =>
      // Intersect two sorted U16 arrays
      let result = _BitArray.create(_base, size().min(ba.size()))
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            i = i + 1
          elseif a > b then
            j = j + 1
          else
            result._bits.push(a)
            i = i + 1
            j = j + 1
          end
        end
      end
      result
    | let br: _BitRange box =>
      // Filter: keep only entries present in the bitmap
      let result = _BitArray.create(_base, size())
      for rel in _bits.values() do
        let abs_idx = _Bits.get_index(_base, rel)
        if br(abs_idx) then
          result._bits.push(rel)
        end
      end
      result
    | let rle: _BitRLE box =>
      // Filter: keep only entries present in the RLE
      let result = _BitArray.create(_base, size())
      for rel in _bits.values() do
        let abs_idx = _Bits.get_index(_base, rel)
        if rle(abs_idx) then
          result._bits.push(rel)
        end
      end
      result
    end


  fun op_xor(that: _Container box): _Container =>
    """
    Symmetric difference of `this` container with `that`.
    """
    match that
    | let ba: _BitArray box =>
      // Symmetric difference of two sorted U16 arrays
      let result = _BitArray.create(_base, size() + ba.size())
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            result._bits.push(a)
            i = i + 1
          elseif a > b then
            result._bits.push(b)
            j = j + 1
          else
            i = i + 1
            j = j + 1  // Present in both: excluded
          end
        end
      end
      while i < _bits.size() do
        try
          result._bits.push(_bits(i)?)
        end
        i = i + 1
      end
      while j < ba._bits.size() do
        try
          result._bits.push(ba._bits(j)?)
        end
        j = j + 1
      end
      if result._bits.size() >= _Bits.bitarray_max_capacity() then
        _result_as_bitrange(result)
      else
        result
      end
    | let br: _BitRange box =>
      let bm = _to_bitmap()
      bm.xor_in_place(br._get_bitmap())
      _wrap_bitmap(bm)
    | let rle: _BitRLE box =>
      let bm = _to_bitmap()
      bm.xor_in_place(rle._to_bitmap())
      _wrap_bitmap(bm)
    end


  fun op_and_not(that: _Container box): _Container =>
    """
    Subtraction: elements in `this` but not in `that`.
    """
    match that
    | let ba: _BitArray box =>
      // Remove entries present in `that` from sorted array
      let result = _BitArray.create(_base, size())
      var i: USize = 0
      var j: USize = 0
      while (i < _bits.size()) and (j < ba._bits.size()) do
        try
          let a = _bits(i)?
          let b = ba._bits(j)?
          if a < b then
            result._bits.push(a)
            i = i + 1
          elseif a > b then
            j = j + 1
          else
            i = i + 1
            j = j + 1  // Present in both: excluded
          end
        end
      end
      while i < _bits.size() do
        try
          result._bits.push(_bits(i)?)
        end
        i = i + 1
      end
      result
    | let br: _BitRange box =>
      // Filter: keep only entries NOT present in the bitmap
      let result = _BitArray.create(_base, size())
      for rel in _bits.values() do
        let abs_idx = _Bits.get_index(_base, rel)
        if not br(abs_idx) then
          result._bits.push(rel)
        end
      end
      result
    | let rle: _BitRLE box =>
      // Filter: keep only entries NOT present in the RLE
      let result = _BitArray.create(_base, size())
      for rel in _bits.values() do
        let abs_idx = _Bits.get_index(_base, rel)
        if not rle(abs_idx) then
          result._bits.push(rel)
        end
      end
      result
    end


  fun _result_as_bitrange(ba: _BitArray box): _BitRange ref^ =>
    """
    Convert a `_BitArray` result to a `_BitRange` when it exceeds capacity.
    """
    let br = _BitRange.create(ba._base)
    for rel in ba._bits.values() do
      br.set(_Bits.get_index(ba._base, rel))
    end
    br


  fun _wrap_bitmap(bm: BitMap ref): _Container =>
    """
    Wrap a `BitMap` result in the appropriate container type based on
    cardinality.
    """
    let card = bm.cardinality()
    if card < _Bits.bitarray_max_capacity() then
      let result = _BitArray.create(_base, card)
      for k in bm.keys() do
        result._bits.push(_Bits.get_rel_index(k))
      end
      result
    else
      let br = _BitRange.create(_base)
      for k in bm.keys() do
        br.set(k)
      end
      br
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
