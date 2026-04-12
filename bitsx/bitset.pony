use "debug"

use "../algorithmsx"
use "../collectionsx"
use "../assertx"
use "../formatx"


type _Container is (_BitArray | _BitRange | _BitRLE)
  """
  The types of bit containers that the current `BitSet` implementation is able to
  manage. Supports sparse arrays (`_BitArray`), dense bitmaps (`_BitRange`),
  and run-length encoded runs (`_BitRLE`).
  """


class ref BitSet
  """
  A `BitSet` is an optimized data structure that can manage large sets of bits
  independantly of their density. It can optimize storage of a large number of
  bits still with good performance. Bits are identified in the `BitSet` by their
  indices, so a `BitSet` can also be seen as a set of integers.

  `BitSet` support individual bit operations (`set`, `unset`, `flip`, etc.) as
  well as range of bits operations (`set_range`, `flip_range`, `get_range`, etc.)
  or set operations (`or`, `and`, `intersects`, `contains`, etc.).

  Bits in the `BitSet` are stored in a collection of containers that are small
  enough to fit in CPU cache, so we can do operations on multiple **slices** of
  `BitSet`. The containers are of different types depending on the number of bits
  set in the container. For example, if only 2 bits are set in a container, it's
  more efficient to store them as an array with the position of these bits, while
  if half the bits in the container range are set, it's easier to store these
  bits in a bitmap. Each range of bits in the `BitSet` are managed by one of the
  three container types (`_BitArray`, `_BitRange` or `_BitRLE`). The type of
  container of a range of bits can change depending on the bit operations executed.
  """

  let _containers: ArtTree[_Container]
    """
    The collection of containers whose union constitutes the bits in the `BitSet`.
    Stored in an Adaptive Radix Tree (ART) keyed by container base for O(k)
    lookup independent of container count.
    """

  let _capacity_hint: USize
    """
    Per-container capacity hint derived from the `len` argument passed to
    `create`. Capped at `_Bits.bitarray_max_capacity()` because larger values
    are handled by `_BitRange` (fixed-size) or `_BitRLE` (run-count bounded).
    Passed to `_BitArray.create` to pre-allocate the backing array and avoid
    resize cycles when many bits are set within a single 2^16 interval.
    """

  var _log: (BitSetLog ref | None)
    """
    Optional container-event logger. When non-`None`, every container
    creation, type-conversion, and deletion is recorded as a CSV row.
    Pass a `BitSetLog` to `create` to enable instrumentation.
    """

  new create(len: USize = 0, log: (BitSetLog ref | None) = None) =>
    """
    Construct a new empty `BitSet`.

    The optional `len` argument is a hint for the expected number of bits per
    container interval (2^16-wide). When non-zero it pre-allocates the backing
    array of newly created `_BitArray` containers, reducing reallocations during
    bulk inserts. Values above `_Bits.bitarray_max_capacity()` are clamped
    because denser intervals use `_BitRange` (fixed 8 KB) regardless.
    """
    _containers = ArtTree[_Container].create()
    _capacity_hint = len.min(_Bits.bitarray_max_capacity())
    _log = log


  fun apply(index: USize): Bool =>
    """
    Returns `true` if the bit with index `index` is present in the `BitSet`, that
    is has a `true` value, `false` otherwise.
    """
    let base = _Bits.get_base(index)
    match _get_container(base)
    | (let container: _Container box, true) =>
      container(index)
    else
      false
    end


  fun ref set(index: USize): Bool =>
    """
    Adds the given `index` to the set and returns `true` if the provided `index`
    was already in the set.

    Setting a bit can cause a data structure change to use a more efficient
    bits container.
    """
    let base = _Bits.get_base(index)
    match _get_container(base)
    | (let container: _Container, true) =>
      let old_bit = container.set(index)
      _restructure(container, "set")
      old_bit
    else
      // We need to create a new container. The more size+performance efficient
      // when there is only 1 bit is `_BitArray`.
      let new_container = _new_container[_BitArray](base, _capacity_hint)
      new_container.set(index)
      _log_create(new_container, "set")
      _store_container(new_container)
      false
    end


  fun ref flip(index: USize): Bool =>
    """
    Flips the index between being in the set (`true`) or not in the set (`false`)
    values. Returns `true` if the index was in the set prior to the flip.

    Flipping a bit can cause a data structure change to use a more efficient
    bits container.
    """
    let base = _Bits.get_base(index)
    match _get_container(base)
    | (let container: _Container, true) =>
      let old_bit = container.flip(index)
      _restructure(container, "flip")
      old_bit
    else
      // We need to create a new container. The more size+performance efficient
      // when there is only 1 bit is `_BitArray`.
      let new_container = _new_container[_BitArray](base, _capacity_hint)
      new_container.flip(index)
      _log_create(new_container, "flip")
      _store_container(new_container)
      false
    end


  fun ref unset(index: USize): Bool =>
    """
    Removes the bit at given `index` from the set and returns `true` if the
    bit was not present in the set.

    Unsetting a bit can cause a data structure change to use a more efficient
    bits container.
    """
    let base = _Bits.get_base(index)
    match _get_container(base)
    | (let container: _Container, true) =>
      let old_bit = container.unset(index)
      _restructure(container, "unset")
      old_bit
    else
      true
    end


  fun _new_container[C: _Container](base: USize, nb_bits: USize = 1): _Container =>
    """
    Create a new container of recommended `C` type, but the function heuristic
    could decide to return another type. `nb_bits` is the number of bits that
    we plan to store in that container in the next operations. It is forwarded
    to `_BitArray.create` as a pre-allocation hint for the backing array.
    """
    iftype C <: _BitArray then
      _BitArray.create(base, nb_bits)
    elseif C <: _BitRange then
      _BitRange.create(base)
    elseif C <: _BitRLE then
      _BitRLE.create(base)
    else
      Debug("[BitSet._new_container] Invalid type of container. Returning _BitArray for now...")
      _BitArray.create(base, nb_bits)
    end


  fun _get_container(base: USize): ((this->_Container | None), Bool) =>
    """
    Get the container with key `base` from the ART. Returns the container if
    found, and sets `_2` to `true`. Else `_2` is `false`.
    """
    match _containers.get(base)
    | let c: this->_Container => (c, true)
    | None => (None, false)
    end


  fun ref _store_container(container: _Container) =>
    """
    Stores the given `container` into the ART, replacing the previous container
    if one existed at the same base.
    """
    let base = container.get_base()
    _containers.insert(base, container)


  fun ref _delete_container(container: _Container) ? =>
    """
    Delete a container from the ART because its last bit has been deleted.
    Raises an error if the container is not present.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    let base = container.get_base()
    let was_present = _containers.get(base) isnt None
    _containers.delete(base)
    Fact(was_present,
         Format("[BitSet._delete_container] Container with base={}" +
                " not present in collection; can't remove it", base))?


  fun _get_containers(): this->ArtTree[_Container] =>
    """
    Package-private accessor for the collection of containers.
    """
    _containers


  fun ref _convert[C: _Container](container: _Container): _Container =>
    """
    Change the structure of the `container` parameter to become another type of
    container `C`.
    """
    let base = container.get_base()
    let result = _new_container[C](base, container.cardinality())
    // For range conversions, try to use set_range when source is _BitRLE
    match container
    | let rle: _BitRLE box =>
      iftype C <: _BitRange then
        for run in rle._get_runs().values() do
          let abs_from = _Bits.get_index(base, run._1)
          let abs_to = _Bits.get_index(base, (run._1.usize() + run._2).u16())
          result.set_range(abs_from, abs_to)
        end
        return result
      end
    end
    for i in container.keys() do
      result.set(i)
    end
    result


  fun ref _restructure(
    container: _Container,
    trigger: String = "")
    : (_Container | None)
  =>
    """
    Change the type of container if need for storage or performance optimization.
    The given `container` has its content transferred to a new optimized, bit
    set-equivalent, container that is returned. If no optimization is required,
    then nothing is done.

    The new container replaces the old one in the collection of containers of the
    `BitSet`. The new container is returned.

    When a container is empty, it is removed from the `BitSet`. In that case,
    `None` is returned.

    `trigger` is the name of the calling `BitSet` method, recorded in log output
    when a `BitSetLog` is attached.
    """
    // A container is removed from the collection of containers when it is empty.
    if container.is_empty() then
      _log_delete(container, trigger)
      try
        _delete_container(container)?
      end
      return None
    end

    match container
    | let cont: _BitRange =>
      // A `_BitRange` is transformed to a `_BitArray` when it is under-capacity.
      if (cont.cardinality() < _Bits.bitrange_min_capacity()) and
         (cont.cardinality() >= _Bits.bitarray_min_capacity()) then
        _log_convert(cont, "BA", trigger)
        let new_container: _Container = _convert[_BitArray](cont)
        _store_container(new_container)
        return new_container
      end
    | let cont: _BitArray =>
      // A `_BitArray` is transformed to a `_BitRange` when it is over-capacity.
      if (cont.cardinality() >= _Bits.bitrange_min_capacity()) and
         (cont.cardinality() < _Bits.bitrange_max_capacity()) then
        _log_convert(cont, "BR", trigger)
        let new_container: _Container = _convert[_BitRange](cont)
        _store_container(new_container)
        return new_container
      end
    | let cont: _BitRLE =>
      let card = cont.cardinality()
      let num_runs = cont.size()
      if (card < _Bits.bitarray_max_capacity()) and
         (num_runs >= (card / 2)) then
        // Better as _BitArray: too many runs relative to cardinality
        _log_convert(cont, "BA", trigger)
        let new_container: _Container = _convert[_BitArray](cont)
        _store_container(new_container)
        return new_container
      elseif (card >= _Bits.bitarray_max_capacity()) and
             (num_runs > _Bits.bitrle_max_runs()) then
        // Better as _BitRange: too many runs for RLE to be efficient
        _log_convert(cont, "BR", trigger)
        let new_container: _Container = _convert[_BitRange](cont)
        _store_container(new_container)
        return new_container
      end
    end
    container


  fun _clone_container(c: _Container box): _Container =>
    """
    Create a deep copy of a container. Used by set algebra operations that need
    to copy containers from another BitSet.
    """
    match c
    | let ba: _BitArray box => ba.clone()
    | let br: _BitRange box => br.clone()
    | let rle: _BitRLE box => rle.clone()
    end


  // - Instrumentation helpers ---------------------------------------------------

  fun box _cname(c: _Container box): String =>
    """
    Short type-code string for a container, used in log output.
    Returns `"BitAArray"` for `_BitArray`, `"BitRange"` for `_BitRange`, `"BitRLE"` for `_BitRLE`.
    """
    match c
    | let _: _BitArray box => "BitArray"
    | let _: _BitRange box => "BitRange"
    | let _: _BitRLE box => "BitRLE"
    end


  fun ref _log_create(c: _Container, trigger: String) =>
    """
    Emit a CREATE event to the logger, if one is attached.
    Call this after the first bit operation on a freshly created container,
    so that `c.cardinality()` reflects the initial content.
    """
    match _log
    | let log: BitSetLog ref =>
      log.log_create(c.get_base(), _cname(c), c.cardinality(), trigger)
    end


  fun ref _log_convert(c: _Container, to_type: String, trigger: String) =>
    """
    Emit a CONVERT event to the logger, if one is attached.
    Call this before converting `c` to another type, so that the source
    cardinality is captured.
    """
    match _log
    | let log: BitSetLog ref =>
      log.log_convert(c.get_base(), _cname(c), to_type, c.cardinality(), trigger)
    end


  fun ref _log_delete(c: _Container, trigger: String) =>
    """
    Emit a DELETE event to the logger, if one is attached.
    Call this when a container is removed because it became empty.
    """
    match _log
    | let log: BitSetLog ref =>
      log.log_delete(c.get_base(), _cname(c), trigger)
    end


  fun ref _replace_containers(new_cs: Array[_Container] ref) =>
    """
    Replace the contents of the ART with the elements from `new_cs`.
    Used by in-place set algebra operations that build a new container list.
    """
    _containers.clear()
    for c in new_cs.values() do
      _containers.insert(c.get_base(), c)
    end


  // - Query methods (HashSet-compatible) ----------------------------------------

  fun contains(index: USize): Bool =>
    """
    Returns `true` if the bit at `index` is set. Alias for `apply()`.
    """
    apply(index)


  fun cardinality(): USize =>
    """
    Returns the total number of bits set across all containers.
    """
    var total: USize = 0
    for k in _containers.keys() do
      match _containers.get(k)
      | let c: _Container box => total = total + c.cardinality()
      end
    end
    total


  fun size(): USize =>
    """
    Returns the number of elements in the set. Alias for `cardinality()`.
    """
    cardinality()


  fun is_empty(): Bool =>
    """
    Returns `true` if the `BitSet` contains no set bits.
    """
    _containers.size() == 0


  fun ref clear() =>
    """
    Remove all elements from the `BitSet`.
    """
    _containers.clear()


  fun min(): USize ? =>
    """
    Returns the index of the lowest bit set in the `BitSet`. If empty, raises an error.
    """
    let keys_iter = _containers.keys()
    if not keys_iter.has_next() then error end
    let first_key = keys_iter.next()?
    match _containers.get(first_key)
    | let c: _Container box => c.min()?
    else
      error
    end


  fun max(): USize ? =>
    """
    Returns the index of the highest bit set in the `BitSet`. If empty, raises an error.
    """
    let keys_iter = _containers.rkeys()
    if not keys_iter.has_next() then error end
    let last_key = keys_iter.next()?
    match _containers.get(last_key)
    | let c: _Container box => c.max()?
    else
      error
    end


  // - Iteration ----------------------------------------------------------------

  fun keys(forward: Bool = true): Iterator[USize]^ =>
    """
    Iterate over all set bit indices. When `forward` is `true` (default),
    indices are yielded in ascending order; when `false`, in descending order.
    """
    _BitSetKeyIterator(this, forward)


  // - Range operations ---------------------------------------------------------

  fun ref set_range_in_place(from: USize, to: USize) =>
    """
    Set all bits in the open range `[from, to)`. Alias for `set_range`.
    """
    set_range(from, to)


  fun ref set_range(from: USize, to: USize) =>
    """
    Set all bits in the open range `[from, to)`.
    """
    if from >= to then return end
    var base = _Bits.get_base(from)
    let last_base = _Bits.get_base(to - 1)
    while base <= last_base do
      let interval_low = _Bits.get_index(base, 0)
      let interval_high = _Bits.get_index(base + 1, 0)
      let clamped_from = from.max(interval_low)
      let clamped_to = to.min(interval_high)
      
      if (clamped_from == interval_low) and (clamped_to == interval_high) then
        let br = _BitRange.create(base)
        br.set_range(interval_low, interval_high)
        _log_create(br, "set_range")
        _store_container(br)
      else
        match _get_container(base)
        | (let container: _Container, true) =>
          container.set_range(clamped_from, clamped_to)
          _restructure(container, "set_range")
        else
          let range_size = clamped_to - clamped_from
          let new_container = _new_container[_BitArray](base, range_size)
          new_container.set_range(clamped_from, clamped_to)
          _log_create(new_container, "set_range")
          _store_container(new_container)
          // Restructure might be needed if clamped range is large
          match _get_container(base)
          | (let c: _Container, true) => _restructure(c, "set_range")
          end
        end
      end
      base = base + 1
    end


  fun ref unset_range(from: USize, to: USize) =>
    """
    Clear all bits in the open range `[from, to)`.
    """
    if from >= to then return end
    var base = _Bits.get_base(from)
    let last_base = _Bits.get_base(to - 1)
    while base <= last_base do
      let interval_low = _Bits.get_index(base, 0)
      let interval_high = _Bits.get_index(base + 1, 0)
      let clamped_from = from.max(interval_low)
      let clamped_to = to.min(interval_high)
      
      if (clamped_from == interval_low) and (clamped_to == interval_high) then
        _containers.delete(base)
      else
        match _get_container(base)
        | (let container: _Container, true) =>
          container.unset_range(clamped_from, clamped_to)
          _restructure(container, "unset_range")
        end
      end
      base = base + 1
    end


  fun ref flip_range(from: USize, to: USize) =>
    """
    Flip all bits in the open range `[from, to)`.
    """
    if from >= to then return end
    var base = _Bits.get_base(from)
    let last_base = _Bits.get_base(to - 1)
    while base <= last_base do
      let interval_low = _Bits.get_index(base, 0)
      let interval_high = _Bits.get_index(base + 1, 0)
      let clamped_from = from.max(interval_low)
      let clamped_to = to.min(interval_high)
      
      if (clamped_from == interval_low) and (clamped_to == interval_high) then
        match _get_container(base)
        | (let container: _Container, true) =>
          let inverted = container.invert()
          _store_container(inverted)
          _restructure(inverted, "flip_range")
        else
          let br = _BitRange.create(base)
          br.set_range(interval_low, interval_high)
          _log_create(br, "flip_range")
          _store_container(br)
        end
      else
        match _get_container(base)
        | (let container: _Container, true) =>
          container.flip_range(clamped_from, clamped_to)
          _restructure(container, "flip_range")
        else
          let range_size = clamped_to - clamped_from
          let new_container = _new_container[_BitArray](base, range_size)
          new_container.flip_range(clamped_from, clamped_to)
          _log_create(new_container, "flip_range")
          _store_container(new_container)
          match _get_container(base)
          | (let c: _Container, true) =>
            _restructure(c, "flip_range")
          end
        end
      end
      base = base + 1
    end


  fun get_range(from: USize, to: USize): BitSet^ =>
    """
    Create a new `BitSet` containing only the bits with indices in the open
    range `[from, to)`. Bits from this set that fall outside that range are not
    included. Returns an empty `BitSet` if `from >= to`, consistent with all
    other range operations.

    Example:
    ```pony
    let bs = BitSet
    bs.set_range(10, 30)
    let sub = bs.get_range(15, 25)
    // sub contains bits 15..24 only
    ```
    """
    let result = BitSet
    if from >= to then return result end

    var base = _Bits.get_base(from)
    let last_base = _Bits.get_base(to - 1)
    while base <= last_base do
      match _get_container(base)
      | (let container: _Container box, true) =>
        let interval_low  = _Bits.get_index(base, 0)
        let interval_high = _Bits.get_index(base + 1, 0)
        let cloned = _clone_container(container)
        cloned.unset_range(interval_low, from.max(interval_low))
        cloned.unset_range(to.min(interval_high), interval_high)
        if not cloned.is_empty() then
          result._containers.insert(base, cloned)
        end
      end
      base = base + 1
    end
    result


  // - Clone --------------------------------------------------------------------

  fun clone(): BitSet^ =>
    """
    Deep copy of the `BitSet`. Clones each container directly rather than
    iterating individual bits.
    """
    let result = BitSet
    for c in _collect_containers().values() do
      result._containers.insert(c.get_base(), c)
    end
    result


  // - Set algebra helpers -------------------------------------------------------

  fun ref _collect_containers_ref(): Array[_Container] =>
    """
    Collect all containers from the ART into an array in key-sorted order.
    Only callable when `self` is `ref`. Used by in-place set algebra methods.
    """
    let result = Array[_Container](_containers.size())
    for k in _containers.keys() do
      match _containers.get(k)
      | let c: _Container => result.push(c)
      end
    end
    result


  fun _collect_containers(): Array[_Container] =>
    """
    Collect all containers from the ART as clones, in key-sorted order.
    Works with any receiver capability. Used by copying set algebra and when
    accessing another BitSet's containers.
    """
    let result = Array[_Container]
    for k in _containers.keys() do
      match _containers.get(k)
      | let c: _Container box => result.push(_clone_container(c))
      end
    end
    result


  fun _insert_result(r: BitSet ref, c: _Container) =>
    """
    Insert a container into the result BitSet's ART.
    """
    r._containers.insert(c.get_base(), c)


  // - Set algebra (in-place, mutating ref methods) -----------------------------

  fun ref union(that: BitSet box) =>
    """
    Add all elements from `that` into `this` set. Uses a two-pointer merge over
    sorted container arrays with container-level bulk operations.
    """
    let result = Array[_Container]
    let this_cs = _collect_containers_ref()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          result.push(tc)
          i = i + 1
        elseif tb > ob then
          result.push(oc)
          j = j + 1
        else
          let merged = tc.op_or(oc)
          if not merged.is_empty() then
            result.push(merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end
      i = i + 1
    end
    while j < that_cs.size() do
      try result.push(that_cs(j)?) end
      j = j + 1
    end
    _replace_containers(result)


  fun ref intersect(that: BitSet box) =>
    """
    Remove elements not in `that`. After this, only elements present in both
    sets remain. Uses a two-pointer merge with container-level intersection.
    """
    let result = Array[_Container]
    let this_cs = _collect_containers_ref()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and(oc)
          if not merged.is_empty() then
            result.push(merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    _replace_containers(result)


  fun ref difference(that: BitSet box) =>
    """
    Symmetric difference: flip each element from `that` in `this` set. Uses a
    two-pointer merge with container-level XOR.
    """
    let result = Array[_Container]
    let this_cs = _collect_containers_ref()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          result.push(tc)
          i = i + 1
        elseif tb > ob then
          result.push(oc)
          j = j + 1
        else
          let merged = tc.op_xor(oc)
          if not merged.is_empty() then
            result.push(merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end
      i = i + 1
    end
    while j < that_cs.size() do
      try result.push(that_cs(j)?) end
      j = j + 1
    end
    _replace_containers(result)


  fun ref remove(that: BitSet box) =>
    """
    Remove all elements of `that` from `this` set (set subtraction). Uses a
    two-pointer merge with container-level AND NOT.
    """
    let result = Array[_Container]
    let this_cs = _collect_containers_ref()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          result.push(tc)
          i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and_not(oc)
          if not merged.is_empty() then
            result.push(merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end
      i = i + 1
    end
    _replace_containers(result)


  // - Set algebra (copying, return new BitSet) ---------------------------------

  fun op_or(that: BitSet box): BitSet^ =>
    """
    Union: elements in `this` or `that`. Uses a two-pointer merge with
    container-level bulk operations.
    """
    let result = BitSet
    let this_cs = _collect_containers()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          _insert_result(result, tc)
          i = i + 1
        elseif tb > ob then
          _insert_result(result, oc)
          j = j + 1
        else
          let merged = tc.op_or(oc)
          if not merged.is_empty() then
            _insert_result(result, merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(result, this_cs(i)?) end
      i = i + 1
    end
    while j < that_cs.size() do
      try _insert_result(result, that_cs(j)?) end
      j = j + 1
    end
    result


  fun op_and(that: BitSet box): BitSet^ =>
    """
    Intersection: elements in both `this` and `that`. Uses a two-pointer merge with
    container-level bulk operations.
    """
    let result = BitSet
    let this_cs = _collect_containers()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and(oc)
          if not merged.is_empty() then _insert_result(result, merged) end
          i = i + 1
          j = j + 1
        end
      end
    end
    result


  fun op_xor(that: BitSet box): BitSet^ =>
    """
    Symmetric difference: elements in `this` or `that` but not both. Uses a
    two-pointer merge with container-level bulk operations.
    """
    let result = BitSet
    let this_cs = _collect_containers()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          _insert_result(result, tc)
          i = i + 1
        elseif tb > ob then
          _insert_result(result, oc)
          j = j + 1
        else
          let merged = tc.op_xor(oc)
          if not merged.is_empty() then
            _insert_result(result, merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(result, this_cs(i)?) end
      i = i + 1
    end
    while j < that_cs.size() do
      try _insert_result(result, that_cs(j)?) end
      j = j + 1
    end
    result


  fun without(that: BitSet box): BitSet^ =>
    """
    Elements in `this` but not in `that` (set subtraction). Uses a two-pointer
    merge with container-level bulk operations.
    """
    let result = BitSet
    let this_cs = _collect_containers()
    let that_cs = that._collect_containers()
    var i: USize = 0
    var j: USize = 0
    while (i < this_cs.size()) and (j < that_cs.size()) do
      try
        let tc = this_cs(i)?
        let oc = that_cs(j)?
        let tb = tc.get_base()
        let ob = oc.get_base()
        if tb < ob then
          _insert_result(result, tc)
          i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and_not(oc)
          if not merged.is_empty() then
            _insert_result(result, merged)
          end
          i = i + 1
          j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(result, this_cs(i)?) end
      i = i + 1
    end
    result


  // - Predicates ---------------------------------------------------------------

  fun eq(that: BitSet box): Bool =>
    """
    Returns `true` if both sets contain exactly the same elements.
    """
    let this_keys = _containers.keys()
    let that_keys = that._containers.keys()

    var k_this: USize = 0
    var k_that: USize = 0
    var has_this = this_keys.has_next()
    var has_that = that_keys.has_next()

    if has_this then try k_this = this_keys.next()? end end
    if has_that then try k_that = that_keys.next()? end end

    while has_this or has_that do
      if has_this and has_that then
        if k_this < k_that then
          match _containers.get(k_this)
          | let c: _Container box => if not c.is_empty() then
              return false
            end
          end
          has_this = this_keys.has_next()
          if has_this then try k_this = this_keys.next()? end end
        elseif k_this > k_that then
          match that._containers.get(k_that)
          | let c: _Container box => if not c.is_empty() then
              return false
            end
          end
          has_that = that_keys.has_next()
          if has_that then try k_that = that_keys.next()? end end
        else
          // Same key
          match (_containers.get(k_this), that._containers.get(k_that))
          | (let ct: _Container box, let ot: _Container box) =>
            if not ct.is_equal(ot) then
              return false
            end
          end
          has_this = this_keys.has_next()
          if has_this then try k_this = this_keys.next()? end end
          has_that = that_keys.has_next()
          if has_that then try k_that = that_keys.next()? end end
        end
      elseif has_this then
        match _containers.get(k_this)
        | let c: _Container box => if not c.is_empty() then
            return false
          end
        end
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
      else // has_that
        match that._containers.get(k_that)
        | let c: _Container box => if not c.is_empty() then
            return false
          end
        end
        has_that = that_keys.has_next()
        if has_that then try k_that = that_keys.next()? end end
      end
    end
    true


  fun ne(that: BitSet box): Bool =>
    """
    Returns `true` if the sets differ.
    """
    not eq(that)


  fun le(that: BitSet box): Bool =>
    """
    Returns `true` if every element in `this` is also in `that` (subset or equal).
    """
    let this_keys = _containers.keys()
    let that_keys = that._containers.keys()

    var k_this: USize = 0
    var k_that: USize = 0
    var has_this = this_keys.has_next()
    var has_that = that_keys.has_next()

    if has_this then try k_this = this_keys.next()? end end
    if has_that then try k_that = that_keys.next()? end end

    while has_this do
      if not has_that then
        // this has containers left, that doesn't.
        match _containers.get(k_this)
        | let c: _Container box => if not c.is_empty() then
            return false
          end
        end
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
        continue
      end

      if k_this < k_that then
        // this has a container that doesn't exist in that.
        match _containers.get(k_this)
        | let c: _Container box => if not c.is_empty() then
            return false
          end
        end
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
      elseif k_this > k_that then
        // that has a container that doesn't exist in this.
        // This is fine for subset.
        has_that = that_keys.has_next()
        if has_that then try k_that = that_keys.next()? end end
      else
        // Same key, compare containers
        match (_containers.get(k_this), that._containers.get(k_that))
        | (let ct: _Container box, let ot: _Container box) =>
          if not ct.is_subset(ot) then
            return false
          end
        end
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
        has_that = that_keys.has_next()
        if has_that then try k_that = that_keys.next()? end end
      end
    end
    true


  fun lt(that: BitSet box): Bool =>
    """
    Returns `true` if `this` is a strict subset of `that`.
    """
    (size() < that.size()) and le(that)


  fun ge(that: BitSet box): Bool =>
    """
    Returns `true` if `that` is a subset of `this` (superset or equal).
    """
    that.le(this)


  fun gt(that: BitSet box): Bool =>
    """
    Returns `true` if `this` is a strict superset of `that`.
    """
    that.lt(this)


  fun intersects(that: BitSet box): Bool =>
    """
    Returns `true` if at least one element is common to both sets.
    """
    let this_keys = _containers.keys()
    let that_keys = that._containers.keys()

    var k_this: USize = 0
    var k_that: USize = 0
    var has_this = this_keys.has_next()
    var has_that = that_keys.has_next()

    if has_this then try k_this = this_keys.next()? end end
    if has_that then try k_that = that_keys.next()? end end

    while has_this and has_that do
      if k_this < k_that then
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
      elseif k_this > k_that then
        has_that = that_keys.has_next()
        if has_that then try k_that = that_keys.next()? end end
      else
        // Same key, check if containers intersect
        match (_containers.get(k_this), that._containers.get(k_that))
        | (let ct: _Container box, let ot: _Container box) =>
          if ct.intersects(ot) then
            return true
          end
        end
        has_this = this_keys.has_next()
        if has_this then try k_this = this_keys.next()? end end
        has_that = that_keys.has_next()
        if has_that then try k_that = that_keys.next()? end end
      end
    end
    false


class _BitSetKeyIterator is Iterator[USize]
  """
  Lazy iterator that chains the `keys()` iterators from each container in a
  `BitSet`, yielding all set bit indices in order (forward or backward).

  Containers are collected from the ART in key-sorted order at creation time,
  then iterated lazily per container.
  """

  let _containers: Array[_Container]
    """
    The list of containers that are enumerated.
    """

  let _forward: Bool
    """
    Moving forward or backward.
    """

  var _ci: USize
    """
    Current container index.
    """

  var _current_iter: Iterator[USize]
    """
    Iterator for the current container (forward mode).
    """

  var _reverse_keys: Array[USize]
    """
    Collected keys in reverse for backward mode.
    """

  var _ri: USize
    """
    Current index into `_reverse_keys` (backward mode).
    """

  new create(bs: BitSet box, forward: Bool = true) =>
    """
    Create and initialize the iterator. A snapshot of the containers
    from the ART structure is done at that time and ulterior
    changes to the ART are not taken into account.
    """
    // Collect containers from ART in key-sorted order (cloned for ref access)
    _containers = bs._collect_containers()
    _forward = forward
    if forward then
      _ci = 0
      _current_iter = _next_forward_iter(_containers, 0)
      _reverse_keys = Array[USize]
      _ri = 0
    else
      _ci = _containers.size()
      _current_iter = _EmptyUSizeIterator
      _reverse_keys = Array[USize]
      _ri = 0
      _load_prev_reverse()
    end


  fun tag _next_forward_iter(cs: Array[_Container] box, from: USize)
    : Iterator[USize] =>
    """
    Find the next non-empty container iterator starting at index `from`.
    """
    var idx = from
    while idx < cs.size() do
      try
        let it = cs(idx)?.keys()
        if it.has_next() then
          return it
        end
      end
      idx = idx + 1
    end
    _EmptyUSizeIterator


  fun ref _load_prev_reverse() =>
    """
    Load the previous container's keys in reverse order for backward iteration.
    """
    _reverse_keys.clear()
    _ri = 0
    while _ci > 0 do
      _ci = _ci - 1
      try
        let fwd = Array[USize]
        for k in _containers(_ci)?.keys() do
          fwd.push(k)
        end
        if fwd.size() > 0 then
          var i = fwd.size()
          repeat
            i = i - 1
            try _reverse_keys.push(fwd(i)?) end
          until i == 0 end
          return
        end
      end
    end


  fun ref has_next(): Bool =>
    """
    Is there a key remaining in the iterator?
    """
    if _forward then
      if _current_iter.has_next() then
        return true
      end
      _ci = _ci + 1
      while _ci < _containers.size() do
        try
          _current_iter = _containers(_ci)?.keys()
          if _current_iter.has_next() then
            return true
          end
        end
        _ci = _ci + 1
      end
      false
    else // Backward
      if _ri < _reverse_keys.size() then
        return true
      end
      _load_prev_reverse()
      _ri < _reverse_keys.size()
    end


  fun ref next(): USize ? =>
    """
    Return the next entry from the iterator. In case the iterator
    has been created with backward way, that's the previous key.
    """
    if _forward then
      _current_iter.next()?
    else // Backward
      let v = _reverse_keys(_ri)?
      _ri = _ri + 1
      v
    end


class _EmptyUSizeIterator is Iterator[USize]
  """
  Sentinel empty iterator returned when there is no more
  container to explore in the ART data structure.
  """

  fun ref has_next(): Bool =>
    """
    There are no entries in the empty iterator.
    """
    false


  fun ref next(): USize ? =>
    """
    Trying to reach the next entry of the empty iterator raises
    an error.
    """
    error
