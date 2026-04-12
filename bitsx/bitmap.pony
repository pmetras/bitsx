use "collections"

use "../debugx"
use "../collectionsx"
use "../assertx"
use "../formatx"


class BitMap is (Stringable & Formattable)
  """
  A `BitMap` is a dynamic array of bits.
  """

  var _low: USize
    """
    The low value of `BitMap` interval of bits `[low, high)`. This value can
    change after bits operations or when the `BitMap` is resized.
    """

  var _high: USize
    """
    The high value of `BitMap` interval of bits `[low, high)`. This value can
    change after bits operations or when the `BitMap` is resized.
    """

  var _shift: USize
    """
    The 64-bits alignment that is applied to the interval `[_low, high)`. This
    optimization allows to do some operations in group of 64 bits instead of
    individual bit-by-bit operations. For instance set equality as 64-bits
    boundaries are aligned.

    This field can change after storage compacting or resize operations.
    """

  let _bits: Array[U64]
    """
    The actual bits, where the i'th bit of the `BitMap` is in `_bits((i + _low) / 64)`
    at position `(i + _low) % 64`, where position 0 is the least significant.
    When the interval of bits in the `BitMap` does not have a 0 lower-bound, we
    shift the bits by `_low % 64` to store only significant bits.
    """
    
  new create(low: USize = 0, high: USize = U64(0).bitwidth().usize()) =>
    """
    Create a new empty bitmap to store bits in the open range `[low, high). All
    the initial bits are set to `false`. Note that `high` is not included, meaning
    that the index of the highest bit is `high - 1`.

    The default parameters of `create` construct a dynamic `BitMap` with a default
    capacity for 64 bits, in the interval `[0, 64)`.

    The `BitMap` has no fixed capacity and its size automatically and dynamically
    increases depending on bits in the set. The `low` and `high` parameters are
    only indicators of the intent range of bits that can be used to optimize
    storage allocation.

    Of course `high >= low`. If that's not the case, a warning message is printed
    and the bounds are inverted, resulting into an empty `BitMap`.
    """
    let width = U64(0).bitwidth().usize()
    try
      Fact(high >= low,
           Format("[BitMap.create] Higher bound ({})" +
                  " of range can't be lower than lower bound ({})."
                  " It will be set to {}",
                  [high; low; low]))?
    end
    _low = low
    _high = high.max(low)   // We correct default minimum value...
    _shift = low / width
    
    let len = if _high == _low then
      0
    else
      (((_high - 1) / width) + 1) - (_low / width)
    end
    _bits = Array[U64].init(0, len)
    //Debug("INFO [BitMap.create] Allocated array of size = " + len.string())


  new from_string(s: String box^) ? =>
    """
    Create a new `BitMap` from its binary string representation. The resulting
    `BitMap` is in the interval `[0, N)`, where `N` depends on the size of the
    string parameter `s`.

    The `String` parameter `s` must be a *valid* binary representation, meaning
    that it must start with `0b` followed only by the characters `0` (`false`),
    `1` (`true`) or `_` (nop separator). The bits are supposed to be Big-endian,
    with the highest bit on the left and the less significant (index 0) on the
    right.

    An error is generated if the string is not a valid binary representation.
    By extension, `"0b"` is the empy set and creates an empty `BitMap`.

    Example of call:
    ```pony
    let b = BitMap.from_string("0b00001010_00111100")
    ```
    """
    _low = 0
    _high = 0
    _shift = 0

    let width = U64(0).bitwidth().usize()
    let length = s.size()

    // Binary prefix `0b` is mandatory.
    // Use Fact (not Assert) so this raises in release builds too — the caller
    // may intentionally pass invalid strings and rely on the error being raised
    // (e.g. h.assert_error tests). Assert is debug-only: a no-op in release
    // mode would let `length - 2` underflow and trigger a gigantic allocation.
    Fact(not ((length < 2) or (s(0)? != '0') or ((s(1)? != 'b') and (s(1)? != 'B'))),
         Format("[BitMap.from_string] Initialization string ({}...)"
                " must start with '0b' for binary", s.substring(0, 8)))?

    // Allocate `_bits` array if needed and initialize to all bits `false`.
    let len = if (length - 2) == 0
      then 0  // No need to allocate array if empty set
    else
      ((length - 2) / width) + 1
    end
    _bits = Array[U64].init(0, len)
    //Debug("INFO [BitMap.from_string] Allocated array of size = " + len.string())

    // Decode the string of bits
    var i: USize = length - 1
    var offset: USize = 0
    var pos: USize = 0
    var v: U64 = 0
    while i > 1 do
      let c: U8 = s(i)?
      if c == '1' then
        v = v or (1 << pos).u64()
        pos = pos + 1
        if pos == width then
          pos = 0
          _set_item(offset, v)
          v = 0
          offset = offset + 1
        end
      elseif (c == '0') then
        pos = pos + 1
        if pos == width then
          pos = 0
          _set_item(offset, v)
          v = 0
          offset = offset + 1
        end
      elseif (c == '_') then
        None // Do nothing when reading separator
      else
        error
      end
      i = i - 1
    end
    if v != 0 then
      _set_item(offset, v)
    end
    // Now we know the high bound of the interval
    _high = (offset * width) + pos


  new from_array[E: (UnsignedInteger[E] & Any val)](digits: Array[E] box, n_bits: USize) =>
    """
    Create a new `BitMap` of exactly `n_bits` bits (interval `[0, n_bits)`),
    packed from a little-endian `Array[E]`. Elements are packed into U64 words
    in order of increasing bit index. Bits beyond `digits.size() * elem_bits`
    are zero-initialised.

    Supports element widths 8, 16, 32, and 64 (multiple elements packed per
    word) and 128 (two words per element).

    Intended for converting sign-magnitude integers (e.g. `MPInt._digits`)
    into a two's complement `BitMap` for bitwise operations.
    """
    let word_bits: USize = 64
    _low = 0
    _high = n_bits
    _shift = 0
    let n_words = (n_bits + (word_bits - 1)) / word_bits
    _bits = Array[U64].init(0, n_words)

    let e_any: Any val = E.from[U8](0)
    let elem_bits: USize = match e_any
      | let _: U8   => 8
      | let _: U16  => 16
      | let _: U32  => 32
      | let _: U64  => 64
      | let _: U128 => 128
      | let _: USize => ifdef ilp32 then 32 else 64 end
      else 64
      end
    if elem_bits <= word_bits then
      // Pack multiple elements per U64 word.
      let elems_per_word = word_bits / elem_bits
      for j in Range(0, n_words) do
        var v: U64 = 0
        for k in Range(0, elems_per_word) do
          let idx = (j * elems_per_word) + k
          if idx < digits.size() then
            try v = v or (digits(idx)?.u64() << (k * elem_bits).u64()) end
          end
        end
        try _bits(j)? = v end
      end
    else
      // U128: two U64 words per element, low word first.
      for j in Range(0, digits.size()) do
        try
          let v = digits(j)?.u128()
          if (j * 2) < n_words then
            try _bits(j * 2)? = v.u64() end
          end
          if ((j * 2) + 1) < n_words then
            try _bits((j * 2) + 1)? = (v >> 64).u64() end
          end
        end
      end
    end


  // - Private functions -------------------------------------------------------

  fun _size(): USize =>
    """
    Return the size of the internal array `_bits`. This private method is used
    by iterators.
    """
    _bits.size()


  fun _get_shift(): USize =>
    """
    Return the shift of the internal array. This is the number of U64 elements
    that the internal array is offset by, i.e. `_low / 64`. Used by iterators
    to convert internal array positions to absolute bit indices.
    """
    _shift


  fun _get_internal_bound(): USize =>
    """
    Return the exclusive upper bound of valid bit indices within the internal
    array coordinate space (i.e. relative to `_shift * 64`). This equals
    `_high - (_shift * 64)` and differs from `size()` (which is `_high - _low`)
    when `_low % 64 != 0`. Used by iterators to correctly bound their scan.
    """
    _high - (_shift * U64(0).bitwidth().usize())


  fun _get_low_mod(): USize =>
    """
    Return the inclusive lower bound of valid bit indices within the internal
    array coordinate space (i.e. relative to `_shift * 64`). This equals
    `_low % 64` and is zero when `_low` is 64-bit aligned. When non-zero,
    positions `[0, _low % 64)` in the first backing word are padding and must
    not be yielded by iterators.
    """
    _low % U64(0).bitwidth().usize()


  fun _get_item(offset: USize): U64 =>
    """
    Get the content of the `_bits` array at index `offset`. This private method
    can be used by iterators.
    
    In case of bug in `BitMap` code and in debug mode, an error message is printed
    when an index out of bounds error occurs and `U64.max_value()` is returned.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    try
      ifdef debug then
        (offset < _bits.size()) or
          Fail(Format("[BitMap._get_item] Can't access element at index {} (size={})",
                      [offset; _bits.size()]))
      end
      _bits(offset)?
    else
      U64.max_value()
    end


  fun ref _set_item(offset: USize, value: U64): U64 =>
    """
    Set the content of the `_bits` array at index `offset` to `value`. It returns
    the old value from the array.

    In case of bug in `BitMap` code and in debug mode, an error message is printed
    when an index out of bounds error occurs and `U64.max_value()` is returned.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    try
      ifdef debug then
        (offset < _bits.size()) or
          Fail(Format("[BitMap._set_item] Can't access element at index {} (size={})",
                      [offset; _bits.size()]))
      end
      _bits(offset)? = value
    else
      U64.max_value()
    end


  fun _values(): Iterator[U64] =>
    """
    Iterator over the elements of the bits container (`_bits` array).
    """
    _bits.values()


  fun _get(offset: USize, pos: USize): Bool =>
    """
    Returns the value of the bit at index `offset` in `_bit` array, in position
    `pos`.
    
    `offset` and `pos` values are supposed to be correct to access `_bits` array.
    In particular, they are shifted by `_shift`. No error is raised and no automatic
    extension of `_bits` happens.
    
    In case of bug in `BitMap` code and in debug mode, an error message is
    printed out and `false` is returned in case of error.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    try
      ifdef debug then
        (offset < _bits.size()) or
          Fail(Format("[BitMap._get] Can't get bit at offset = {}, pos = {}, index = {}",
                      [offset; pos; ((offset * U64(0).bitwidth().usize()) + pos + _low)]))
      end
      (_bits(offset)? and (1 << pos).u64()) != 0
    else
      false
    end


  fun ref _set(offset: USize, pos:USize, value: Bool): Bool =>
    """
    Set the bit at index `offset` in `_bits` array, in position `pos`, to the
    given `value`. Returns the old value of the bit.
    
    `offset` and `pos` values are supposed to be correct to access `_bits` array.
    In particular, they are shifted by `_shift`. No error is raised and no automatic
    extension of `_bits` happens.
    
    In case of bug in `BitMap` code and in debug mode, an error message is
    printed out and `false` is returned in case of error.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    try
      ifdef debug then
        (offset < _bits.size()) or
          Fail(Format("[BitMap._set] Can't set bit at offset = {}, pos = {}, index = {}",
                      [offset; pos; ((offset * U64(0).bitwidth().usize()) + pos + _low)]))
      end
            
      let old_value = _get(offset, pos)
      if value then
        _bits(offset)? = _bits(offset)? or (1 << pos).u64()
      else
        _bits(offset)? = _bits(offset)? and (not (1 << pos).u64())
      end
      old_value
    else
      false
    end


  fun ref _ensure(low: USize, high: USize) =>
    """
    Ensure that the interval `[low, high)` is between the bounds of the `BitMap`
    interval `[_low, _high)`. If that's not the case, then the bounds are
    adjusted and the `BitMap`resized.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    ifdef debug then
      (low <= high) or
        Debug(Format("[BitMap._ensure] Low ({}) must be lower or equal than high ({})",
            [low; high]))
    end

    // Empty set has always its bounds included in anything
    if low == high then
      return
    end

    // Change bounds if needed
    if high > _high then
      _high = high
    end
    if low < _low then
      _low = low
    end
    let width = U64(0).bitwidth().usize()
    let current_size = _size()
    let current_space = _bits.space()
    let needed_size = (((_high - 1) / width) + 1) - (_low / width)
    let new_shift = _low / width
    if (needed_size > current_size) or (new_shift != _shift) then
      let shift_delta = _shift - new_shift
      if shift_delta > 0 then
        // Shifting right: copy to temp first to avoid overlap issues with memcpy
        let tmp = Array[U64].init(0, current_size)
        _bits.copy_to(tmp, 0, 0, current_size)
        if needed_size > current_size then
          _bits.undefined(needed_size)
        end
        // Clear entire array, then copy from temp at shifted position
        try
          for i in Range(0, needed_size) do
            _bits(i)? = 0
          end
        end
        tmp.copy_to(_bits, 0, shift_delta, current_size)
      else
        // No shift needed, just extend and zero new elements
        if needed_size > current_size then
          _bits.undefined(needed_size)
          try
            for i in Range(current_size, needed_size) do
              _bits(i)? = 0
            end
          end
        end
      end
      _shift = new_shift
    end


  fun _get_bits_array(): this->Array[U64] =>
    """
    Package-private accessor for the internal array of bits.
    """
    _bits


  // - Miscelaneous functions --------------------------------------------------

  fun ref clear() =>
    """
    Set all the bits in the set to false.
    
    The size of the underlying data-structure (`_bits` array currently) is not
    changed.

    It returns the current object to be able to chain the command.
    """
    _bits.clear()
    this


  fun size(): USize =>
    """
    Returns the capacity of the `BitMap`, that is the number of bits it could
    store, i.e. the number of integers in interval `[_low, _high)`.

    Caution: this is not the size of the `_bits` array that stores the bits!
    """
    _high - _low


  fun max(): USize ? =>
    """
    Returns the index of the highest bit set in the `BitMap`. If the `BitMap`
    is empty (no bits set to `true`), it raises an error.
    
    If an error occurs because of a bug in the code, it prints out an error
    message before raising an error.
    """
    // Loop to find the highest item not empty
    for i in Range(_size() - 1, -1, -1) do
      let v = _get_item(i)
      if v != 0 then
        // clz == Count leading zeros
        // https://llvm.org/docs/LangRef.html#llvm-ctlz-intrinsic
        let index = ((i + _shift + 1) * U64(0).bitwidth().usize()) - v.clz().usize() - 1
        return index
      end
    end
    // Empty bitset
    error


  fun min(): USize ? =>
    """
    Returns the index of the lowest bit set in the `BitMap`. If the `BitMap`
    is empty (no bits set to `true`), it raises an error.
    
    If an error occurs because of a bug in the code, it prints out an error
    message before raising an error.
    """
    for i in Range(0, _size()) do
      let v = _get_item(i)
      if v != 0 then
        // ctz == Count trailing zeros
        // https://llvm.org/docs/LangRef.html#llvm-cttz-intrinsic
        let index = ((i + _shift) * U64(0).bitwidth().usize()) + v.ctz().usize()
        return index
      end
    end
    // Empty bitmap
    error


  fun clone(): BitMap ref^ =>
    """
    Clone the `BitMap`. It creates a copy of the `BitMap` with the same definition
    interval `[low, high)` as the original.
    """
    let twin = BitMap(_low, _high)
    _bits.copy_to(twin._bits, 0, 0, _bits.size())
    twin


  fun ref copy_from(that: BitMap box) =>
    """
    Overwrite the words of this `BitMap` with those of `that` using a bulk
    array copy. Both bitmaps must cover the same interval (same word count).
    Used by container types to avoid word-by-word loops when copying bitmap
    data into an already-allocated `BitMap`.
    """
    that._bits.copy_to(_bits, 0, 0, that._bits.size())


  fun eq(that: box->BitMap): Bool =>
    """
    Two `BitMap`s are equals if they have the same bits set. The underlying
    data structure can be different, that is we can compare bitmaps on different
    intervals.
    """
    // Compare element by element over the union of both array ranges, using
    // logical U64 positions. Elements outside a bitmap's array are treated as 0.
    let lo = _shift.min(that._shift)
    let hi = (_shift + _size()).max(that._shift + that._size())
    for logical in Range(lo, hi) do
      let a: U64 = if (logical >= _shift) and (logical < (_shift + _size())) then
          _get_item(logical - _shift)
        else
          0
        end
      let b: U64 = if (logical >= that._shift) and (logical < (that._shift + that._size())) then
          that._get_item(logical - that._shift)
        else
          0
        end
      if a != b then
        return false
      end
    end
    // If we get there, `BitMaps` are equals
    true


  fun ref compact(): BitMap =>
    """
    Try compacting the underlying data-structure, eventually relasing unused space
    for garbage collection.
    
    The ability to reduce the size of the `_bits` array depends on the lowest and
    highest bits set (see `min` and `max`) and the `compact` operation can result
    in no changes. Also it can lead to memory fragmentation.

    When the `BitMap` is compacted, it changes the `_low` and `_high` values.

    It returns the current object to be able to chain the command.
    """
    var i_min: USize = _size()
    for i in Range(0, _size()) do
      if _get_item(i) != 0 then
        i_min = i
        break
      end
    end

    var i_max: USize = 0
    if i_min != _size() then
      for i_back in Range(_size() - 1, -1, -1) do
        // Range loop OK with USize: -1 wraps to USize.max_value()
        if _get_item(i_back) != 0 then
          i_max = i_back
          break
        end
      end
      if i_min <= i_max then
        // We hope we can copy over `_bits` itself... Not documented in stdlib.
        _bits.copy_to(_bits, i_min, 0, (i_max - i_min) + 1)
        _bits.truncate((i_max - i_min) + 1)
        _low = i_min * U64(0).bitwidth().usize()
        _high = (i_max + 1) * U64(0).bitwidth().usize()
        _shift = i_min
      end
    else
      // The bitset is empty because we did not found a non-null element
      _bits.truncate(0)
      _low = 0
      _high = 0
      _shift = 0
    end
    this


  fun is_empty(): Bool =>
    """
    Returns `true` if the set contains no `true` bits.
    """
    for v in _values() do
      if v != 0 then
        return false
      end
    end
    true


  // - Random access -----------------------------------------------------------

  fun ref update(index: USize, value: Bool): Bool =>
    """
    Sets the bit at the given index to the specified value. The capacity of the
    `BitMap` is eventually increased if necessary.

    Returns the old value of the bit at that index in the set.
    """
    if value then
      set(index)
    else
      unset(index)
    end


  fun apply(index: USize): Bool =>
    """
    Returns the value of the `index`th bit in the set.
    
    No automatic extension of the underlying data-structure is done if the `index`
    value is outside the bounds `[_low, _high)` of the `BitMap`, but `false` is
    returned as a `BitMap` is initialized to `false` by default.
    """
    if (_low <= index) and (index < _high) then
        let offset = (index / U64(0).bitwidth().usize()) - _shift   // The index in the array
        let pos = index % U64(0).bitwidth().usize()                 // The position within the element of the array
        _get(offset, pos)
    else
      false
    end


  fun ref set(index: USize): Bool =>
    """
    Set the bit at the given index to `true`. If the index was already in the
    set, the function does nothing. The capacity of the `BitMap` is eventually
    increased if necessary. It returns the previous value of the bit at that index
    in the set.
    """
    _ensure(index, index + 1)

    let offset = (index / U64(0).bitwidth().usize()) - _shift   // The index in the array
    let pos = index % U64(0).bitwidth().usize()                 // The position within the element of the array
    _set(offset, pos, true)


  fun ref unset(index: USize): Bool =>
    """
    Remove the `index` bit from the bitset. If the bit at index is not set, the
    function does nothing. The capacity of the `BitMap` is eventually increased
    if necessary. It returns the previous value of the bit at that index in the
    set.
    """
    _ensure(index, index + 1)
    
    let offset = (index / U64(0).bitwidth().usize()) - _shift   // The index in the array
    let pos = index % U64(0).bitwidth().usize()                 // The position within the element of the array
    _set(offset, pos, false)


  fun ref flip(index: USize): Bool =>
    """
    Flips the value of the bit at `index`. If the bit was `true` (resp. `false`),
    make it `false` (resp. `true`). Returns the old value of the bit.
    """
    _ensure(index, index + 1)
    
    let offset = (index / U64(0).bitwidth().usize()) - _shift   // The index in the array
    let pos = index % U64(0).bitwidth().usize()                 // The position within the element of the array
    _set(offset, pos, not _get(offset, pos))


  // - Range operations --------------------------------------------------------
  // Range operations apply on an open range of bits in the set.
  
  fun ref _op_range_in_place(from: USize, to: USize,
                             op_range_eq: {ref (USize)},
                             op_range_lt: {ref (USize)},
                             op_range_id: {ref (USize)},
                             op_range_gt: {ref (USize)}): BitMap =>
    """
    Apply a bit logical operation `op` on the open range `[from; to)` of bits of the
    current `BitMap`. `from` index is included while `to` index is not.

    The `BitMap` capacity is eventually extended so that `[from; to)` becomes a
    valid indices interval.

    - `op_range_eq` lambda is applied when the range is contained in a single index
    of `_bits` aray.
    - `op_range_lt` lambda is applied when the low bits of an element of `_bits` are
    in the range, but not the whole element.
    - `op_range_id` lambda is applied when all the bits of an element of `_bits` are
    in the range.
    - `op_range_gt` lambda is applied when the high bits of an element of `_bits` are
    in the range, but not the whole element.

    It returns the current object so that range operation can be chained.
    """
    // No-op operation
    if from >= to then
      return this
    end

    // Check that we are withing the bounds
    _ensure(from, to)

    let width = U64(0).bitwidth().usize()
    let from_offset = (from / width) - _shift   // The index in the array
    let to_offset = (to / width) - _shift
    let to_pos = to % width

    if from_offset == to_offset then
      op_range_eq(from_offset)
      return this
    end

    op_range_lt(from_offset)
    for i in Range(from_offset + 1, to_offset) do
      op_range_id(i)
    end
    // Update last element only when we are not starting a new one.
    if to_pos != 0 then
      op_range_gt(to_offset)
    end
    this


  fun ref set_range_in_place(from: USize, to: USize): BitMap =>
    """
    Set the bits in the open range `[from; to)` and change the current `BitMap`.
    Note that `from` index is included while `to` is not. If `from` >= `to`,
    nothing is done.

    The `BitMap` capacity is eventually extended so that `[from; to)` becomes a
    valid indices interval.
    """
    let max_val = U64.max_value()
    let width = U64(0).bitwidth().usize()
    let from_pos = (from % width).u64()
    let to_pos = (to % width).u64()
    _op_range_in_place(from, to,
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) or ((max_val << from_pos) and ((1 << to_pos) - 1)))},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) or (max_val << from_pos))},
                       {ref (i: USize)(self = this) => self._set_item(i, max_val)},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) or ((1 << to_pos) - 1))})


  fun ref set_range(from: USize, to: USize): BitMap =>
    """
    Return a copy of the `BitMap` with bit values in open range `[from; to)` set
    to `true`. Note that `from` index is included while `to` is not. If `from`
    >= `to`, then nothing is done and a clone of the current object is returned.

    The `BitMap` created is on the same bits interval.
    """
    let result = clone()
    result.set_range_in_place(from, to)
    result


  fun ref unset_range_in_place(from: USize, to: USize): BitMap =>
    """
    Unset the bits in the open range `[from; to)` and change the current `BitMap`.
    Note that `from` index is included while `to` is not. If `from` >= `to`,
    nothing is done.

    The `BitMap` capacity is eventually extended so that `[from; to)` becomes a
    valid indices interval.
    """
    let max_val = U64.max_value()
    let width = U64(0).bitwidth().usize()
    let from_pos = (from % width).u64()
    let to_pos = (to % width).u64()
    _op_range_in_place(from, to,
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) and (((1 << from_pos) - 1) or (max_val << to_pos)))},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) and ((1 << from_pos) - 1))},
                       {ref (i: USize)(self = this) => self._set_item(i, 0)},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) and (max_val << to_pos))})


  fun unset_range(from: USize, to: USize): BitMap =>
    """
    Return a copy of the `BitMap` with bit values in open range `[from; to)` set
    to `false`. Note that `from` index is included while `to` is not. If `from`
    >= `to`, then nothing is done and a clone of the current object is returned.

    The `BitMap` created is of the same bits interval and no attempt is done to
    reclaim storage.
    """
    let result = clone()
    result.unset_range_in_place(from, to)
    result


  fun ref flip_range_in_place(from: USize, to: USize): BitMap =>
    """
    Flips the value of the bits in the open range `[from; to)` and change the
    current `BitMap`. Note that `from` index is included while `to` is not.
    If `from` >= `to`, nothing is done.

    The `BitMap` capacity is eventually extended so that `[from; to)` becomes a
    valid indices interval.
    """
    let max_val = U64.max_value()
    let width = U64(0).bitwidth().usize()
    let from_pos = (from % width).u64()
    let to_pos = (to % width).u64()
    _op_range_in_place(from, to,
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) xor ((max_val << from_pos) and ((1 << to_pos) - 1)))},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) xor (max_val << from_pos))},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) xor max_val)},
                       {ref (i: USize)(self = this) => self._set_item(i, self._get_item(i) xor ((1 << to_pos) - 1))})


  fun flip_range(from: USize, to: USize): BitMap =>
    """
    Creates a new `BitMap` with bits in the open range `[from; to) flipped
    from the current bits set. Note that `from` index is included while `to` is
    not. If `from` >= `to`, nothing is done and the result is a clone of the
    current object.

    The `BitMap` created is of the same bits interval.
    """
    let result = clone()
    result.flip_range_in_place(from, to)
    result


  fun get_range(from: USize, to: USize): BitMap =>
    """
    Create a new `BitMap` from the bits with indices in the open range
    `[from; to)` in the original object. Note that bit at index `to` is not
    included. The result can be a subset or a superset of the original object,
    depending on the `[from, to)` compared with the bits interval of the current
    object.

    The lower bound of the interval is set to `from` and the upper bound to `to`.
    These bounds don't need to be in the creation interval of the current `BitMap`,
    eventually resulting in an empty `BitMap`. If `from >= to`, an empty `BitMap`
    is returned, consistent with all other range operations.

    Example:
    ```pony
    let a = BitMap.from_string("0b_00001010_00111100")
    let b = a.get_range(4, 10)
    Assert(b.formatted_string() == "0b_00000010_00110000")?
    let c = a.get_range(20, 30)
    Assert(c.is_empty())?
    ```
    """

    if (from >= to) or is_empty() then
      return BitMap(from, from)
    end

    let result = BitMap(from, to)

    let max_val = U64.max_value()
    let width = U64(0).bitwidth().usize()
    let from_pos = (from % width).u64()
    let to_pos = (to % width).u64()
    let from_offset = from / width
    let to_offset = to / width

    // We apply the transformation only on the common parts
    if (to_offset < _shift) or (from_offset >= (_shift + _size())) then
      return result // Empty selection
    end

    // Interval bounds are on the same _bits element
    if from_offset == to_offset then
      result._set_item(from_offset - result._shift,
          _get_item(from_offset - _shift) and (((1 << from_pos) - 1) xor ((1 << to_pos) - 1)))
      return result
    end

    let min_size = _size().min(result._size())
    if _shift > result._shift then
      let delta = _shift - result._shift
      // Lower bound
      result._set_item(delta, _get_item(0) and (max_val << from_pos))
      if min_size > 1 then // Prevent inifinite loop
        // Common parts
        for offset in Range(1, min_size - 1) do
          result._set_item(offset + delta, _get_item(offset))
        end
        // Higher bound: distinct element from lower bound
        if to_pos != 0 then
          result._set_item((min_size - 1) + delta,
              _get_item(min_size - 1) and ((1 << to_pos) - 1))
        else
          result._set_item((min_size - 1) + delta, _get_item(min_size - 1))
        end
      elseif to_pos != 0 then
        // min_size == 1: lower and upper bounds share the same result element.
        // Apply upper mask to the already lower-bound-masked result.
        result._set_item(delta,
            result._get_item(delta) and ((1 << to_pos) - 1))
      end
    else
      let delta = result._shift - _shift
      // Lower bound
      result._set_item(0, _get_item(delta) and (max_val << from_pos))
      if min_size > 1 then // Prevent inifinite loop
        // Common parts
        for offset in Range(1, min_size - 1) do
          result._set_item(offset, _get_item(offset + delta))
        end
        // Higher bound: distinct element from lower bound
        if to_pos != 0 then
          result._set_item(min_size - 1,
              _get_item((min_size - 1) + delta) and ((1 << to_pos) - 1))
        else
          result._set_item(min_size - 1, _get_item((min_size - 1) + delta))
        end
      elseif to_pos != 0 then
        // min_size == 1: lower and upper bounds share the same result element.
        // Apply upper mask to the already lower-bound-masked result.
        result._set_item(0,
            result._get_item(0) and ((1 << to_pos) - 1))
      end
    end
    result


  // - Set operations ----------------------------------------------------------

  fun ref not_in_place(): BitMap =>
    """
    Perform the logical `not` operation on the current `BitMap`, inverting all
    its bits. Note that the current `BitMap` is modified to contain the result.
    
    CAUTION: Only bits within the range `[low, high)` are inverted.
    If `low > 0`, it means that the `false` by default bits with indices lower than
    `low` won't be inverted and the operation is not a true logical NOT!
    """
    let width = U64(0).bitwidth().usize()
    let max_val = U64.max_value()
    
    for i in Range(0, _size()) do
      _set_item(i, not _get_item(i))
    end
    
    // We must mask bits outside of [low, high) range if boundaries are not
    // on U64 boundaries.
    if _size() > 0 then
      // Mask low bits
      let low_pos = _low % width
      if low_pos != 0 then
        let mask = max_val << low_pos.u64()
        _set_item(0, _get_item(0) and mask)
      end
      
      // Mask high bits
      let high_pos = _high % width
      if high_pos != 0 then
        let mask = (U64(1) << high_pos.u64()) - 1
        _set_item(_size() - 1, _get_item(_size() - 1) and mask)
      end
    end
    this


  fun op_not(): BitMap =>
    """
    Return a new `BitMap` with all its bits inverted.

    CAUTION: The NOT operation happens only in the range `[low, high)`.
    The lowest bits with indices lower than `low` are not inverted. As they
    default to `false`, they won't become `true` after the operation.
    """
    let result = clone()
    result.not_in_place()
    result


  fun ref and_in_place(that: BitMap box): BitMap =>
    """
    Perform the logical `and` operation between the current `BitMap` and the
    given `that`, doing the intersection of the two sets. Note that the current
    `BitMap` is modified to contain the result.

    Empty `and` any set set returns itself.

    No attempt is done to reduce its memory size after the logical and.
    """
    if is_empty() then
      return this
    end

    // We do a logical `and` on the common part of the two bitsets and we clear
    // the eventual left and right parts.
    let self_end = _shift + _size()
    let that_end = that._shift + that._size()
    let overlap_lo = _shift.max(that._shift)
    let overlap_hi = self_end.min(that_end)

    for i in Range(0, _size()) do
      let logical = i + _shift
      if (overlap_lo < overlap_hi) and (logical >= overlap_lo) and (logical < overlap_hi) then
        // In overlap: AND with that's corresponding element
        _set_item(i, _get_item(i) and that._get_item(logical - that._shift))
      else
        // Outside overlap: clear
        _set_item(i, 0)
      end
    end
    this


  fun op_and(that: BitMap box): BitMap =>
    """
    Return a new `BitMap` containing the bits present in both sets, doing the
    intersection of the two sets. Contrarily to `and_in_place`, the current
    `BitMap` is not modified.

    The result has the same type and bits interval as the current object.
    """
    let result = clone()
    result.and_in_place(that)


  fun ref or_in_place(that: BitMap box): BitMap =>
    """
    Perform the logical `or` operation between the current `BitMap` and the
    given `that`, doing the union of the two sets. Note that the current
    `BitMap` is modified to contain the result.

    The bits interval of the result is `[_low.min(that._low), _high.max(that._high))`.
    """
    _ensure(that._low, that._high)

    // After _ensure, self covers that's range, so self._shift <= that._shift.
    let delta = that._shift - _shift
    for offset in Range(0, that._size()) do
      _set_item(offset + delta, _get_item(offset + delta) or that._get_item(offset))
    end
    this


  fun op_or(that: BitMap box): BitMap =>
    """
    Return a new `BitMap` whose elements are the union of `this` and `that`, that
    is a set whose elements are in `this` or `that` sets. Contrarily to
    `or_in_place`, the current `BitMap` is not modified but a new object is created.

    The result has bits defined in the interval `[_low.min(that._low), _high.max(that._high))`.
    """
    let result = clone()
    result.or_in_place(that)


  fun ref xor_in_place(that: BitMap box): BitMap =>
    """
    Perform the logical `xor` operation between the current `BitMap` and the
    given `that`, building the symetric remainder of the two sets (the elements
    that are in one set but not in the other). Note that the current
    `BitMap` is modified to contain the result.

    The bits interval of the result is `[_low.min(that._low), _high.max(that._high))`.
    """
    _ensure(that._low, that._high)

    // After _ensure, self covers that's range, so self._shift <= that._shift.
    let delta = that._shift - _shift
    for offset in Range(0, that._size()) do
      _set_item(offset + delta, _get_item(offset + delta) xor that._get_item(offset))
    end
    this


  fun op_xor(that: BitMap box): BitMap =>
    """
    Return a new `BitMap` whose elements are the logical xor of `this` and `that`.
    It means that a bit is included in the result only if it is set in `this` or
    `that`, but not in both sets. Contrarily to `xor_in_place`, the current
    `BitMap` is not modified but a new object is created.

    The result has bits defined in the interval `[_low.min(that._low), _high.max(that._high))`.
    """
    let result = clone()
    result.xor_in_place(that)


  fun to_array[E: (UnsignedInteger[E] & Any val)](n_elems: USize): Array[E] val =>
    """
    Extract `n_elems` values of type `E` from this `BitMap` (assumes `_low = 0`).
    Elements are unpacked from U64 words in little-endian order. Intended for
    converting a two's complement `BitMap` back to a sign-magnitude digit array
    (e.g. `MPInt._digits`).

    Supports element widths 8, 16, 32, and 64 (multiple elements per word) and
    128 (two words per element).
    """
    let word_bits: USize = 64
    let e_any: Any val = E.from[U8](0)
    let elem_bits: USize = match e_any
      | let _: U8   => 8
      | let _: U16  => 16
      | let _: U32  => 32
      | let _: U64  => 64
      | let _: U128 => 128
      | let _: USize => ifdef ilp32 then 32 else 64 end
      else 64
      end
    recover val
      let res = Array[E](n_elems)
      if elem_bits <= word_bits then
        let elems_per_word = word_bits / elem_bits
        let mask: U64 =
          if elem_bits == word_bits then
            U64.max_value()
          else
            (U64(1) << elem_bits.u64()) - 1
          end
        for i in Range(0, n_elems) do
          let word = _get_item(i / elems_per_word)
          let shift = ((i % elems_per_word) * elem_bits).u64()
          res.push(E.from[U64]((word >> shift) and mask))
        end
      else
        // U128: two U64 words per element.
        for i in Range(0, n_elems) do
          let lo = _get_item(i * 2).u128()
          let hi =
            if ((i * 2) + 1) < _size() then
              _get_item((i * 2) + 1).u128()
            else
              U128(0)
            end
          res.push(E.from[U128](lo or (hi << 64)))
        end
      end
      res
    end


  fun ref increment(): BitMap =>
    """
    Add 1 to the binary value stored in this `BitMap` (assumes `_low = 0`).
    Carry propagates through the backing `_bits` array. Used for converting
    sign-magnitude negatives to two's complement: `not_in_place()` then
    `increment()`.
    """
    for i in Range(0, _size()) do
      let v = _get_item(i) +~ 1
      _set_item(i, v)
      if v != 0 then break end
    end
    this


  fun ref and_not_in_place(that: BitMap box): BitMap =>
    """
    Perform the logical `and` operation between this `BitMap` and the complement
    of `that`. It selects every bit in the first set that is not in the second
    set. The current is modified and contains the set difference of the two sets.

    Empty set `and not` any set returns empty set.
    """
    if is_empty() then
      return this
    end

    // We do a logical `and not` on the common part of the two bitsets.
    // Outside the overlap, NOT that is all 1s, so self AND all_ones = self
    // (bits outside that's range are unchanged).
    let self_end = _shift + _size()
    let that_end = that._shift + that._size()
    let overlap_lo = _shift.max(that._shift)
    let overlap_hi = self_end.min(that_end)

    for i in Range(0, _size()) do
      let logical = i + _shift
      if (overlap_lo < overlap_hi) and (logical >= overlap_lo) and (logical < overlap_hi) then
        // In overlap: AND NOT with that's corresponding element
        _set_item(i, _get_item(i) and (not that._get_item(logical - that._shift)))
      // else: outside overlap, keep self's bits unchanged
      end
    end
    this


  fun and_not(that: BitMap box): BitMap =>
    """
    Perform the logical `and` operation between this `BitMap` and the complement
    of `that`. It selects every bit in the first set that is not in the second
    set. Contrarily to `and_not_in_place`, the current is not modified but a new
    `BitMap` is created that contains the set difference of the two sets.
    """
    let result = clone()
    result.and_not_in_place(that)


  fun cardinality(): USize =>
    """
    Returns the number of bits set to true.

    TODO: As some operations in `BitSet` are based on cardinality, do we need
    to cache the cardinality value?
    """
    var card: USize = 0
    for v in _values() do
      /* Old implementation obsoleted after reading LLVM documentation
         (https://llvm.org/docs/LangRef.html#llvm-ctpop-intrinsic).

      // We use Brian Kernighan's algorithm
      // (https://graphics.stanford.edu/~seander/bithacks.html#CountBitsSetKernighan)
      var v_temp = v
      while v_temp != 0 do
        card = card + 1
        v_temp = v_temp and (v_temp - 1)
      end
      */
      // New implementation using Pony/LLVM intrinsic `ctpop`.
      card = card + v.popcount().usize()
    end
    card


  fun intersects(that: BitMap box): Bool =>
    """
    Determines if the intersection of `that` with the current object is empty
    or not. Returns `true` if `this` and `that` have common bits (at least one).
    By definition, the empty set does not intersect any other set.
    """
    let min_size = _size().min(that._size())
    let delta = that._shift - _shift
    for offset in Range(0, min_size) do
      if (_get_item(offset) and that._get_item(offset + delta)) != 0 then
        return true
      end
    end
    false


  fun contains(that: BitMap box): Bool =>
    """
    Returns `true` if all the bits of `that` `BitMap` are included in the current
    `BitMap`, `false` otherwise. By definition, the empty set is contained in
    any set.
    """
    // The empty set is contained in any set, but a non-empty set is not
    // contained in the empty set.
    if that.is_empty() then
      return true
    end
    if is_empty() then
      return false
    end

    // Check that every set bit in `that` is also set in `self`, using logical
    // U64 positions to handle different shifts correctly.
    let lo = that._shift
    let hi = that._shift + that._size()
    for logical in Range(lo, hi) do
      let b = that._get_item(logical - that._shift)
      if b != 0 then
        let a: U64 = if (logical >= _shift) and (logical < (_shift + _size())) then
            _get_item(logical - _shift)
          else
            0
          end
        if (a and b) != b then
          return false
        end
      end
    end
    true


  // - String conversions ------------------------------------------------------
  // Convert a BitMap to strings

  fun string(): String iso^ =>
    """
    Returns a string representation of the `BitMap`. It is a *long*
    [Big-endian](https://en.wikipedia.org/wiki/Endianness)
    string of `0` and `1`, with the less significant bit (index = 0) on the right
    of the string. The `0b` binary prefix is present.
    
    The string representation displays all the bits of `BitMap` in the range
    [0, high). It means that leading `0` are representative and that if `s`
    is a string that is a valid binary, the `from_string + string` call is
    idempotent:

    ```pony
    let st = BitMap.from_string(s)?.string()
    BitMap.from_string(st)?.string() = st
    ```

    or for any `bm: BitMap`: `from_string(bm.string())?.string() == bm.string()`.

    See [`format](#format), [`formatted_string`](#formatted_string) or
    [`hex_dump`](#hex_dump) for other string representations.

    Here is an example of a `BitMap` representation as string. 
    ```pony
      "0b0000101000111100"
    ```
    """
    // Output exactly `_high` bits so that `from_string` round-trips correctly:
    // `from_string` sets `_high` to the number of characters after "0b",
    // so we trim `(n + _shift) * 64 - _high` leading characters from the raw bit string.
    let n = _size()
    let total_bits = (n + _shift) * 64
    let skip = total_bits - _high   // leading bits to omit
    var result = recover iso String(2 + _high) end
    result.append("0b")
    // Build the raw full-width bit string, then append only the suffix from `skip` onward.
    var raw = recover iso String(total_bits) end
    for wi in Range(0, n) do
      let v = _get_item(n - 1 - wi)
      raw.append(Format("{:064b}", v))
    end
    for _ in Range(0, _shift) do
      raw.append("0000000000000000000000000000000000000000000000000000000000000000")
    end
    result.append(raw.substring(skip.isize()))
    result


  fun formatted_string(short: Bool = true, separator: Bool = true, prefix: Bool = true): String iso^ =>
    """
    Returns a string representation of the `BitMap` formatted according to the
    parameters. It is a *long* [Big-endian](https://en.wikipedia.org/wiki/Endianness)
    string of `0` and `1`, with the less significant bit (index = 0) on the right
    of the string.
    
    There can be non-significant `0` in front of the string when `short` is
    `false`. When `short` is `true`, we remove non significant `0`.
    
    A `_` separates each block of 8 bits when `separator` is `true`.

    When `prefix` is `false`, the leading binary prefix `0b` is not prefixed.
    
    Here is a *short* example of a `BitMap` representations as string.
    ```pony
      let bs = BitMap.from_string("0b1010_00111100")
      h.assert_true("0b_00001010_00111100" == bs.formatted_string(true, true))
      h.assert_true("101000111100" == bs.formatted_string(true, true, false)
    ```

    See also [`format`](#format)
    """
    let n = _size()
    // Upper bound on output size (may overestimate when short=true strips leading bytes).
    let needed_size =
      (if prefix then 2 else 0 end) +
      ((n + _shift) * 64) +
      (if separator then (n + _shift) * 8 else 0 end)
    var result = recover iso String(needed_size) end

    var leading = true   // Still skipping non-significant leading zero bytes?
    // `after_first` tracks whether at least one separator-eligible character
    // (prefix or digit byte) has been emitted, so that separators are placed
    // correctly: `"0b_01000111"` not `"0b01000111_"`.
    var after_first = false
    var any_digits = false  // Any digit byte emitted (controls shift padding)?

    if prefix then
      result.append("0b")
      after_first = true
    end

    // Emit words from most-significant to least-significant (big-endian).
    // Count up and map index wi to word (n - 1 - wi) to avoid a descending
    // Range over an unsigned type.
    for wi in Range(0, n) do
      let v = _get_item(n - 1 - wi)
      // Emit most-significant byte first (byte 7 down to byte 0).
      for bi in Range(0, 8) do
        let x = (v >> ((7 - bi).u64() * 8)).u8()

        // In short mode, skip leading all-zero bytes.
        if (x == 0) and short and leading then
          continue
        end
        leading = false

        // Separator before every byte except the very first eligible character.
        if separator and after_first then
          result.push('_')
        end

        // Write the 8 bits of this byte directly, MSB first.
        for k in Range(0, 8) do
          result.push('0' + ((x >> (7 - k).u8()) and 1))
        end
        after_first = true
        any_digits = true
      end
    end

    // Append padding words for any words below _shift, but only when at
    // least one digit byte was emitted.
    if any_digits then
      for _ in Range(0, _shift) do
        if separator then
          result.append("_00000000_00000000_00000000_00000000_00000000_00000000_00000000_00000000")
        else
          result.append("0000000000000000000000000000000000000000000000000000000000000000")
        end
      end
    end
    result
  

  fun format(spec: String = "#0_b"): String =>
    """
    Format the bitmap using the `Formattable` specification `spec`.
    The default is to use binary with `0b` prefix.

    ```BNF
    format_spec ::= [options][width_and_precision][type]
    options ::= [[fill]align]["#"]["0"]
    fill ::= <any character>
    align ::= "<" | ">" | "=" | "^"
    width_and_precision ::= [width_with_grouping][precision_with_grouping]
    width_with_grouping ::= [width][grouping]
    precision_with_grouping ::= "." [precision][grouping] | "." grouping
    width ::= digit+
    precision ::= digit+
    grouping ::= "_"
    type ::= "b" | "o" | "x" | "X"
    ```

    **Fill**: If a valid align value is specified, it can be preceded by a fill
    character that can be any character and defaults to a space if omitted.

    **Alignment**:

    * `'<'`: Forces the field to be left-aligned within the available space (this is
    the default for most objects).
    * `'>'`: Forces the field to be right-aligned within the available space (this
    is the default for numbers).
    * `'='`: Forces the padding to be placed after the sign (if any) but before the
    digits. This is used for printing fields in the form '+000000120'. This
    alignment option is only valid for numeric types. It becomes the default for
    numbers when '0' immediately precedes the field width.
    * `'^'`: Forces the field to be centered within the available space.

    Note that unless a minimum field width is defined, the field width will always
    be the same size as the data to fill it, so that the alignment option has no
    meaning in this case.

    `'#'`: Add `0b` prefix.

    **Grouping**: `'_'`: Add underscore every 4 digits.
    
    **Type**: Determines how the data must be presented.

    * `'b'`: Binary format. The default. Outputs the number in base 2.
    * `'x'`: Hex format. Outputs the number in base 16, using lower-case letters
    for the digits above 9.
    * `'X'`: Hex format. Outputs the number in base 16, using upper-case letters
    for the digits above 9. In case `'#'` is specified, the prefix '0x' will be
    upper-cased to '0X' as well.
    """
    // TODO Support decimal representation
    let fspec = FormatSpec(spec)

    let tc = fspec.type_char
    let upper = tc == 'X'

    let n = _size()
    let is_hex = (tc == 'x') or (tc == 'X')
    // Number of output chars representing exactly `_high` significant bits.
    // For binary: one char per bit.  For hex: one char per nibble, rounded up.
    let high_chars: USize = if is_hex then (_high + 3) / 4 else _high end
    let raw_digits_base: String val = recover
      if is_hex then
        // For hex, each byte = 2 chars; skip is always a multiple of 2.
        // Total hex chars = (n + _shift) * 16 (each 64-bit word = 16 nibbles).
        let total_chars = (n + _shift) * 16
        let skip = total_chars - high_chars  // always even
        var s = String(high_chars)
        let base: U8 = if tc == 'x' then 'a' else 'A' end
        
        for wi in Range(0, n) do
          let v = _get_item(n - 1 - wi)
          // Emit most-significant byte first; each byte contributes 2 hex chars.
          for bi in Range(0, 8) do
            let byte_pos = (wi * 16) + (bi * 2)  // char offset from MSB of output
            if byte_pos >= skip then
              let x = (v >> ((7 - bi).u64() * 8)).u8()
              let hi: U8 = (x >> 4) and 0x0f
              let lo: U8 = x and 0x0f
              s.push(if hi < 10 then '0' + hi else (base - 10) + hi end)
              s.push(if lo < 10 then '0' + lo else (base - 10) + lo end)
            end
          end
        end
        for _ in Range(0, _shift) do
          s.append("0000000000000000")
        end
        s
      else
        // For binary, use Format per word then trim with substring.
        // This handles non-byte-aligned _high values correctly.
        let total_chars = (n + _shift) * 64
        let skip = total_chars - high_chars
        var s = String(total_chars)
        for wi in Range(0, n) do
          s.append(Format("{:064b}", _get_item(n - 1 - wi)))
        end
        for _ in Range(0, _shift) do
          s.append("0000000000000000000000000000000000000000000000000000000000000000")
        end
        s.substring(skip.isize())
      end
    end

    // Precision on integers: zero-pad to at least `precision` digits.
    let raw_digits: String val = match fspec.precision
      | let p: USize if raw_digits_base.size() < p =>
        recover
          let s = String(p)
          for k in Range(raw_digits_base.size(), p) do
            s.push('0')
          end
          s.append(raw_digits_base)
          s
        end
      else
        raw_digits_base
      end

    let digits: String val = match fspec.grouping
      | let _: U8 =>
        let group_size: USize = 4
        _apply_grouping(raw_digits, '_', group_size)
      else
        raw_digits
      end

    let prefix: String = if fspec.hash then
        if (tc == 'x')then
          "0x"
        elseif (tc == 'X') then
          "0X"
        else
          "0b"
        end
      else
        ""
      end
    let fill_char: U32 = if fspec.zero then U32('0') else fspec.fill end
    let fill_str: String val = String.from_utf32(fill_char)

    let content_size = prefix.size() + digits.size()
    let width = fspec.width

    if content_size >= width then
      return recover
        let res = String(content_size)
        res.append(prefix)
        res.append(digits)
        res
      end
    end

    let pad = width - content_size

    recover
      let res = String(width)
      // Append `n` copies of the fill character to `res`.
      let do_fill = if fill_char <= 127 then
          let b = fill_char.u8()
          {(r: String ref, n: USize) => for _ in Range(0, n) do r.push(b) end}
        else
          {(r: String ref, n: USize) => for _ in Range(0, n) do r.append(fill_str) end}
        end
      match fspec.align
      | AlignLeft =>
        res.append(prefix)
        res.append(digits)
        do_fill(res, pad)
      | AlignNumeric =>
        res.append(prefix)
        do_fill(res, pad)
        res.append(digits)
      | AlignCenter =>
        let before = pad / 2
        let after = pad - before
        do_fill(res, before)
        res.append(prefix)
        res.append(digits)
        do_fill(res, after)
      else
        do_fill(res, pad)
        res.append(prefix)
        res.append(digits)
      end
      res
    end


  fun _apply_grouping(digits: String val, sep: U8, group_size: USize): String val =>
    """
    Insert `sep` every `group_size` digits counting from the right.
    Returns `digits` unchanged when it is not long enough to need a separator.
    """
    if digits.size() <= group_size then
      return digits
    end

    let n = digits.size()
    let num_seps = (n - 1) / group_size
    recover
      let res = String(n + num_seps)
      for i in Range(0, n) do
        if (i > 0) and (((n - i) % group_size) == 0) then
          res.push(sep)
        end
        try res.push(digits(i)?) end
      end
      res
    end


  fun hex_dump(): String iso^ =>
    """
    Returns an hexadecimal representation of the underlying `Array[U64]`.
    This string could eventually be used to re-create the `Array` used by the
    `BitMap`. It is enclosed in square brackets `[` and `]`. Each `U64` hexadecimal
    value is separated by a semi-colon, and a line feed is inserted every 10
    elements.
    
    Here is an example of a dump of a small bitset.
    ```pony
      "[as U64: 0xBA630A3C; 0x917EF602]"
    ```
    """
    let needed_size = 10 +                                // [as U64: and ]
      ((_size() + _shift) * (U64(0).bytewidth() + 2)) +   // U64 as hex
      (((_size() + _shift)) * 2) +                        // ; and space. The
                        // correct operation is (((_size() + _shift) - 1) * 2)
                        // that we majorate because of unsigned integers (if = 0).
      (((_size() + _shift) % 10 ) * 2)                    // Line feeds
    var result = recover iso String(needed_size) end

    result.append("[as U64: ")
    var count: ISize = 0
    for i in Range(_size() - 1, -1, -1) do
      // The Range is valid even if _size() == 0
      result.append(Format("{:#010x}", _get_item(i)))
      if i != 0 then
        result.append("; ")
      end
      // Line feed every 10 elements
      count = (count + 1) % 10
      if (count == 0) or (i == -1) then
        result.push('\n')
      end
    end

    for k in Range(0, _shift) do
      if k != (_shift - 1) then
        result.append("0x0000000000000000; ")
      else
        result.append("0x0000000000000000")
      end
      // Line feed every 10 elements
      count = (count + 1) % 10
      if (count == 0) or (k == (_shift - 1)) then
        result.push('\n')
      end
    end

    result.push(']')
    consume result


  // - Conversions to Numbers --------------------------------------------------
  // TODO: All these functions depends on using `U64` as the element brick.
  // TODO: Conversions to numbers are only meaning for very small bitmaps in the
  // interval `[0, 64)`. Do we want to keep these functions?
  
  fun i8(): I8 =>
    """
    Converts the lower byte of the current `BitMap` to a `I8`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).i8()
    end


  fun i16(): I16 =>
    """
    Converts the lower word (2 bytes) of the current `BitMap` to a `I16`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).i16()
    end


  fun i32(): I32 =>
    """
    Converts the lower byte of the current `BitMap` to a `I32`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).i32()
    end


  fun i64(): I64 =>
    """
    Converts the lower bits of the current `BitMap` to a `I64`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).i64()
    end


  fun i128(): I128 =>
    """
    Converts the lower bits of the current `BitMap` to a `I128`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    
    TODO: The code of the function is dependent of the choice of `U64` as
    underlying storage and endianness.
    """
    if _size() == 0 then
      return 0
    elseif (_size() == 1) and (_shift == 0) then
      return _get_item(0).i128()
    elseif (_size() == 1) and (_shift == 1) then
      return ((_get_item(1).u128() << U64(0).bitwidth().u128()) or 0).i128()
    else
      return ((_get_item(1).u128() << U64(0).bitwidth().u128()) or _get_item(0).u128()).i128()
    end


  fun isize(): ISize =>
    """
    Converts the lower bits of the current `BitMap` to a `ISize`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    Also it returns 0 if `ISize` does not correspond to one of the standard types
    `I128`, `I64`, `I32` or `I16`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    let width = ISize(0).bitwidth().isize()
    if width == I16(0).bitwidth().isize() then
      return i16().isize()
    elseif width == I32(0).bitwidth().isize() then
      return i32().isize()
    elseif width == I64(0).bitwidth().isize() then
      return i64().isize()
    elseif width == I128(0).bitwidth().isize() then
      return i128().isize()
    else
      Fail("[BitMap.isize] Can't convert to ISize")
      return 0
    end


  fun ilong(): ILong =>
    """
    Converts the lower bits of the current `BitMap` to a `ILong`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    Also it returns 0 if `ILong` does not correspond to one of the standard types
    `I128`, `I64` or `I32`.
    
    The higher bit of the range is considered a sign bit.
    Example with `i8`:
    ```pony
    let bs1 = BitMap.from_string("0b_11111111")?.i8() // ==> -1
    let bs2 = BitMap.from_string("0b_01111111")?.i8() // ==> 127
    ```
    """
    let width = ILong(0).bitwidth().ilong()
    if width == I32(0).bitwidth().ilong() then
      return i32().ilong()
    elseif width == I64(0).bitwidth().ilong() then
      return i64().ilong()
    elseif width == I128(0).bitwidth().ilong() then
      return i128().ilong()
    else
      Fail("[BitMap.ilong] Can't convert to ILong")
      return 0
    end


  fun u8(): U8 =>
    """
    Converts the lower byte of the current `BitMap` to a `U8`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).u8()
    end


  fun u16(): U16 =>
    """
    Converts the lower word (2 bytes) of the current `BitMap` to a `U16`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).u16()
    end


  fun u32(): U32 =>
    """
    Converts the lower byte of the current `BitMap` to a `U32`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).u32()
    end


  fun u64(): U64 =>
    """
    Converts the lower bits of the current `BitMap` to a `U64`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    """
    if _shift != 0 then
      return 0
    else
      return _get_item(0).u64()
    end


  fun u128(): U128 =>
    """
    Converts the lower bits of the current `BitMap` to a `U128`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    """
    if _size() == 0 then
      return 0
    elseif (_size() == 1) and (_shift == 0) then
      return _get_item(0).u128()
    elseif (_size() == 1) and (_shift == 1) then
      return (_get_item(1).u128() << U64(0).bitwidth().u128()) or 0
    else
      return (_get_item(1).u128() << U64(0).bitwidth().u128()) or _get_item(0).u128()
    end


  fun usize(): USize =>
    """
    Converts the lower bits of the current `BitMap` to a `USize`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    Also it returns 0 if `USize` does not correspond to one of the standard types
    `U128`, `U64`, `U32` or `U16`.
    """
    let width = USize(0).bitwidth()
    if width == U16(0).bitwidth().usize() then
      return u16().usize()
    elseif width == U32(0).bitwidth().usize() then
      return u32().usize()
    elseif width == U64(0).bitwidth().usize() then
      return u64().usize()
    elseif width == U128(0).bitwidth().usize() then
      return u128().usize()
    else
      Fail("[BitMap.usize] Can't convert to USize")
      return 0
    end


  fun ulong(): ULong =>
    """
    Converts the lower bits of the current `BitMap` to a `ULong`, eventually
    losing higher bits. Obviously, the empty set is converted to `0`.
    
    The caller is not notified when a truncature occurs. It can be checked before
    the call with `max`.
    
    Also it returns 0 if `ULong` does not correspond to one of the standard types
    `U128`, `U64` or `U32`.
    """
    let width = ULong(0).bitwidth()
    if width == I32(0).bitwidth().ulong() then
      return i32().ulong()
    elseif width == I64(0).bitwidth().ulong() then
      return i64().ulong()
    elseif width == I128(0).bitwidth().ulong() then
      return i128().ulong()
    else
      Fail("[BitMap.ulong] Can't convert to ULong")
      return 0
    end


  // - Iterators ---------------------------------------------------------------

  fun keys(forward: Bool = true, tb: Bool = true): Iterator[USize]^ =>
    """
    Return an iterator over the indices of the bits set or unset in the `BitMap`.
    
    When `forward` is `true` (the default value), then the indices are provided
    in increasing order, we could say in Little-Endian order. When `forward` is
    `false`, the iterator starts from the highest bit set and decreases the
    indices (Big-Endian order).
    
    When `tb = false`, it loops over the unset bits instead of the set ones.
    """
    _BitMapKeyIterator(this, forward, tb)


  fun values(forward: Bool = true, leading_0: Bool = false): Iterator[Bool]^ =>
    """
    Return an iterator over the value of the bits in the `BitMap`. When `forward`
    is `true` (the default value), the bits are returned in increasing index
    order (from least-significant to most-significant bits). When `forward` is
    `false`, decreasing index order is used instead.

    When `leading_0` is set to `true`, the non-significant 0 MSB bits
    are iterated upon. As they have only meaning in fixed-size bitsets, the
    default is `false`.
    """
    _BitMapValueIterator(this, forward, leading_0)


class _BitMapKeyIterator is Iterator[USize]
  """
  The `_BitMapKeyIterator` iterates over the indices of the bits set to `true` (or
  `false` depending on the constructor parameters) in a `BitMap`.
  
  According to the `Iterator` contract, it is assumed that the code can't call
  `next` without calling `has_next` before. But multiple calls to `has_next`
  without interleaved calls to `next` are possible. Also `next` can error
  without meaning that there are no more elements in the iterator.
  """
  let _bs: BitMap box
    """
    The `BitMap` the iterator iterates on.
    """

  let _forward: Bool
    """
    Do we go with increasing indices (`true`) or decreasing ones (`false`)?
    """

  let _unset: Bool
    """
    When set to `true`, it means that we loop on the unset bits (whose value is
    `false`) in the `BitMap`.
    """

  let _shift: USize
    """
    The shift of the `BitMap`'s internal array in U64 elements. Used to convert
    internal array positions to absolute bit indices.
    """

  var _offset: USize
    """
    The current array index in `_bs.bits`.
    """

  var _pos: USize
    """
    The current position of the bit into the `_bs._bits(_offset)` array element.
    """

  var _found: Bool
    """
    Set to `true` when the index of the next bit has been found.
    """

  var _index_found: USize
    """
    Cache of the absolute index found when checking for existence of next bit.
    """

  let _min_index: USize
    """
    The inclusive lower bound of valid bit indices within the internal array
    coordinate space (i.e. relative to `_shift * 64`). Equals `_low % 64`.
    Positions `[0, _min_index)` in the first backing word are padding bits that
    do not belong to the bitmap's logical range and must never be yielded.
    """

  let _max_index: USize
    """
    The exclusive upper bound of valid bit indices within the internal array
    coordinate space (i.e. relative to `_shift * 64`). Equals
    `_high - _shift * 64`.
    """

  new create(bs: BitMap box, forward: Bool = true, tb: Bool = true) =>
    """
    Constructor of the new iterator, keeping the `BitMap` it iterates on and
    the direction, increasing indices (`forward = true`) or decreasing (`forward
    = false`). When `tb` is `false`, we loop on the unset bits instead of the
    set ones in the `BitMap`.
    """
    _bs = bs
    _forward = forward
    _unset = not tb
    _shift = bs._get_shift()
    _min_index = bs._get_low_mod()
    _max_index = bs._get_internal_bound()
    let width = U64(0).bitwidth().usize()
    if forward then
      _offset = 0
      _pos = _min_index
      _found = false
      _index_found = 0
    else
      // The case where `bs` is empty is treated in `next` so the following
      // initialization can't cause damages.
      let last = if _max_index > 0 then _max_index - 1 else 0 end
      _offset = last / width
      _pos = last % width
      _found = false
      _index_found = USize.max_value()
    end


  fun ref has_next(): Bool =>
    """
    Check if there are other bits set in the `BitMap`, depending on the iteration
    direction.
    """
    // Case of the empty set
    if _bs._size() == 0 then
      return false
    end

    // If we have found the index previously, there is no need to search for
    // the next bit.
    if _found then
      return true
    end
    
    // Loop on the set bits
    let width = U64(0).bitwidth().usize()
    let shift_bits = _shift * width
    if _forward then
      // Increasing indices: use ctz to jump to the next set bit in O(1) per word.
      while (_offset < _bs._size()) do
        let h_raw = _bs._get_item(_offset)
        // For unset iteration flip the word so that zero bits become 1s.
        let h = if _unset then not h_raw else h_raw end
        // Clear bits below _pos (already visited).
        // When _pos = 0: not(U64(1) - 1) = not(0) = U64.max_value(), keeping all bits.
        let h_trimmed = h and not((U64(1) << _pos.u64()) - 1)
        if h_trimmed != 0 then
          _pos = h_trimmed.ctz().usize()
          let idx = (_offset * width) + _pos
          if idx >= _max_index then
            // Beyond the logical extent of the bitmap
            return false
          end
          _found = true
          _index_found = idx + shift_bits
          return true
        end

        // Start again but with next element in _bits.
        _offset = _offset + 1
        _pos = 0
      end
    else
      // Decreasing indices: use clz to jump to the highest set bit in O(1) per word.
      while _index_found != 0 do
        let h_raw = _bs._get_item(_offset)
        // For unset iteration flip the word so that zero bits become 1s.
        let h = if _unset then not h_raw else h_raw end
        // Keep only bits [0, _pos]: U64.max_value() >> (63 - _pos).
        // Avoids the (1 << (_pos+1)) - 1 overflow when _pos = 63.
        let h_trimmed = h and (U64.max_value() >> (63 - _pos).u64())
        if h_trimmed != 0 then
          _pos = 63 - h_trimmed.clz().usize()
          let idx = (_offset * width) + _pos
          if idx < _min_index then
            // Entered the padding region — no more valid bits
            _index_found = 0
            return false
          end
          _found = true
          _index_found = idx + shift_bits
          return true
        end

        // Start again but with previous element in _bits.
        if _offset == 0 then
          break
        end
        _offset = _offset - 1
        _pos = width - 1
      end
    end

    // No more bits
    _found = false
    _index_found = 0
    false


  fun ref next(): USize ? =>
    """
    Return the absolute index of the next bit set in the `BitMap`.
    """
    if _found then
      // If we have found the index previously (with the call to `has_next`, we
      // return it now and we clear the cache. Else we raise an error because
      // `has_next` has not been called.
      let width = U64(0).bitwidth().usize()
      let result = _index_found
      let shift_bits = _shift * width
      _found = false
      if _forward then
        let next_index = _index_found + 1
        _offset = (next_index / width) - _shift
        _pos = next_index % width
        return result
      else
        if _index_found > shift_bits then
          let next_index = _index_found - 1
          _offset = (next_index / width) - _shift
          _pos = next_index % width
        else
          // At or before the start of the internal array; signal exhaustion
          _offset = 0
          _pos = 0
          _index_found = 0
        end
        return result
      end
    else
      // We raise an error because the code should have called `has_next`.
      error
    end


class _BitMapValueIterator is Iterator[Bool]
  """
  The `_BitMapValueIterator` iterates over the values of the bits set in a
  `BitMap`.
  
  According to the `Iterator` contract, it is assumed that the code can't call
  `next` without calling `has_next` before. But multiple calls to `has_next`
  without interleaved calls to `next` are possible. Also `next` can error
  without meaning that there are no more elements in the iterator.
  """
  let _bs: BitMap box
    """
    The `BitMap` the iterator iterates on.
    """

  let _forward: Bool
    """
    Do we go with increasing indices (`true`) or decreasing ones (`false`)?
    """

  let _leading_0: Bool
    """
    Do we iterate over non-significant leading 0?
    """

  let _has_bits: Bool
    """
    Pre-computed empty-set guard. `false` when there is nothing to iterate:
    - For `leading_0 = false`: the bitmap has no set bits (`is_empty()`).
    - For `leading_0 = true`: the backing array is completely absent (`_size() == 0`).
    Stored separately to avoid the ambiguity between "empty set" and "bit 0 is
    the maximum set bit", both of which produce `_max_offset = _max_pos = 0`.
    """

  let _max_offset: USize
    """
    The maximum index in `_bs._bits` where we can go up to.
    """

  let _max_pos: USize
    """
    The maximum bit position in `_bs._bits(_max_offset)` where we can iterate.
    """

  var _offset: USize
    """
    The current array index in `_bs.bits`.
    """

  var _pos: USize
    """
    The current position of the bit into the `_bs._bits(_offset)` array element.
    """

  new create(bs: BitMap box, forward: Bool = true, leading_0: Bool = false) =>
    """
    Constructor of the new iterator, keeping the `BitMap` it iterates on and
    the direction, increasing indices (`forward = true`) or decreasing (`forward
    = false`).

    The `leading_0` value is set to `true` when one wants to iterate on usually
    non-significant Big-endian bits (i.e. bits higher than `max`).
    """
    _bs = bs
    _forward = forward
    _leading_0 = leading_0
    _has_bits = if leading_0 then bs._size() > 0 else not bs.is_empty() end
    
    let max = if not _has_bits then
        0 // sentinel; won't be used because has_next() returns false early
      elseif leading_0 then
        (bs._size() * U64(0).bitwidth().usize()) - 1
      else
        try bs.max()? else 0 end
      end

    _max_offset = max / U64(0).bitwidth().usize()
    _max_pos = max % U64(0).bitwidth().usize()
    if forward then
      _offset = 0
      _pos = 0
    else
      // The case where `bs` is empty is treated in `has_next` so the following
      // initialization can't cause damages.
      _offset = _max_offset
      _pos = _max_pos
    end


  fun ref has_next(): Bool =>
    """
    Check if there are other bits available in the `BitMap`, depending on the
    iteration direction.
    """
    // Case of the empty set: use the pre-computed flag rather than checking
    // _max_offset/_max_pos, which are 0 for both "no set bits" and "bit 0 is
    // the maximum", causing a false negative when only bit 0 is set.
    if not _has_bits then
      return false
    end

    if _forward then
      return ((_offset < _max_offset) or
              ((_offset == _max_offset) and (_pos <= _max_pos)))
    else
      // We take on account that `_pos` will overflow when there are no more bits.
      return ((_offset != 0) or
              ((_offset == 0) and (_pos < U64(0).bitwidth().usize())))
    end


  fun ref next(): Bool =>
    """
    Return the value of the next bit in the `BitMap`.
    """
    let width = U64(0).bitwidth().usize()
    let mask: U64 = (1 << _pos).u64()
    let value = (_bs._get_item(_offset) and mask) != 0
    if _forward then
      if _pos < (width - 1) then
        _pos = _pos + 1
      else
        // Start again but with next element in `_bs._bits`.
        _offset = _offset + 1
        _pos = 0
      end
    else
      if (_pos == 0) and (_offset != 0) then
        _pos = width - 1
        _offset = _offset - 1
      else
        _pos = _pos - 1
      end
    end
    value
