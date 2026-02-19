use "debug"

use "../stdlib/algorithms"
use "../stdlib/collections"
use "../stdlib/assert"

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
  `BitSet`.
  """

  let _containers: ArtTree[_Container]
    """
    The collection of containers whose union constitutes the bits in the `BitSet`.
    Stored in an Adaptive Radix Tree (ART) keyed by container base for O(k)
    lookup independent of container count.
    """

  new create() =>
    """
    Construct a new empty `BitSet`.
    """
    _containers = ArtTree[_Container].create()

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
      _restructure(container)
      old_bit
    else
      // We need to create a new container. The more size+performance efficient
      // when there is only 1 bit is `_BitArray`.
      let new_container = _new_container[_BitArray](base)
      new_container.set(index)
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
      _restructure(container)
      old_bit
    else
      // We need to create a new container. The more size+performance efficient
      // when there is only 1 bit is `_BitArray`.
      let new_container = _new_container[_BitArray](base)
      new_container.flip(index)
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
      _restructure(container)
      old_bit
    else
      true
    end

  fun _new_container[C: _Container](base: USize, nb_bits: USize = 1): _Container =>
    """
    Create a new container of recommended `C` type, but the function heuristic
    could decide to return another type. `nb_bits` is the number of bits that
    we plan to store in that container in the next operations.
    """
    iftype C <: _BitArray then
      _BitArray.create(base)
    elseif C <: _BitRange then
      _BitRange.create(base)
    elseif C <: _BitRLE then
      _BitRLE.create(base)
    else
      Debug("[BitSet._new_container] Invalid type of container. Returning _BitArray for now...")
      _BitArray.create(base)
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
    """
    let base = container.get_base()
    let was_present = _containers.get(base) isnt None
    _containers.delete(base)
    if not was_present then
      Assert(false,
            "[BitSet._delete_container] Container with base=" + base.string() +
            " not present in collection; can't remove it")?
    end

  fun ref _convert[C: _Container](container: _Container): _Container =>
    """
    Change the structure of the `container` parameter to become another type of
    container `C`.
    """
    let base = container.get_base()
    let result = _new_container[C](base)
    // For range conversions, try to use set_range when source is _BitRLE
    match container
    | let rle: _BitRLE box =>
      iftype C <: _BitRange then
        for run in rle._get_runs().values() do
          let abs_from = _Bits.get_index(base, run._1)
          let abs_to = _Bits.get_index(base, run._1 + run._2)
          result.set_range(abs_from, abs_to)
        end
        return result
      end
    end
    for i in container.keys() do
      result.set(i)
    end
    result

  fun ref _restructure(container: _Container): (_Container | None) =>
    """
    Change the type of container if need for storage or performance optimization.
    The given `container` has its content transferred to a new optimized, bit
    set-equivalent, container that is returned. If no optimization is required,
    then nothing is done.

    The new container replaces the old one in the collection of containers of the
    `BitSet`. The new container is returned.

    When a container is empty, it is removed from the `BitSet`. In that case,
    `None` is returned.
    """
    // A container is removed from the collection of containers when it is empty.
    if container.is_empty() then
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
        let new_container: _Container = _convert[_BitArray](cont)
        _store_container(new_container)
        return new_container
      end
    | let cont: _BitArray =>
      // A `_BitArray` is transformed to a `_BitRange` when it is over-capacity.
      if (cont.cardinality() >= _Bits.bitarray_max_capacity()) and
         (cont.cardinality() < _Bits.bitrange_max_capacity()) then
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
        let new_container: _Container = _convert[_BitArray](cont)
        _store_container(new_container)
        return new_container
      elseif (card >= _Bits.bitarray_max_capacity()) and
             (num_runs > _Bits.bitrle_max_runs()) then
        // Better as _BitRange: too many runs for RLE to be efficient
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
    for container in _collect_containers().values() do
      total = total + container.cardinality()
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
      match _get_container(base)
      | (let container: _Container, true) =>
        container.set_range(clamped_from, clamped_to)
        _restructure(container)
      else
        let new_container = _new_container[_BitArray](base)
        new_container.set_range(clamped_from, clamped_to)
        _store_container(new_container)
        // Restructure the newly stored container in case it exceeded capacity
        match _get_container(base)
        | (let container: _Container, true) =>
          _restructure(container)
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
      match _get_container(base)
      | (let container: _Container, true) =>
        container.unset_range(clamped_from, clamped_to)
        _restructure(container)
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
      match _get_container(base)
      | (let container: _Container, true) =>
        container.flip_range(clamped_from, clamped_to)
        _restructure(container)
      else
        let new_container = _new_container[_BitArray](base)
        new_container.flip_range(clamped_from, clamped_to)
        _store_container(new_container)
        match _get_container(base)
        | (let container: _Container, true) =>
          _restructure(container)
        end
      end
      base = base + 1
    end

  // - Clone --------------------------------------------------------------------

  fun clone(): BitSet^ =>
    """
    Deep copy of the `BitSet`. Clones each container directly rather than
    iterating individual bits.
    """
    let r = BitSet
    for c in _collect_containers().values() do
      r._containers.insert(c.get_base(), c)
    end
    r

  // - Set algebra helpers -------------------------------------------------------

  fun ref _collect_containers_ref(): Array[_Container] =>
    """
    Collect all containers from the ART into an array in key-sorted order.
    Only callable when `self` is `ref`. Used by in-place set algebra methods.
    """
    let arr = Array[_Container](_containers.size())
    for k in _containers.keys() do
      match _containers.get(k)
      | let c: _Container => arr.push(c)
      end
    end
    arr

  fun _collect_containers(): Array[_Container] =>
    """
    Collect all containers from the ART as clones, in key-sorted order.
    Works with any receiver capability. Used by copying set algebra and when
    accessing another BitSet's containers.
    """
    let arr = Array[_Container]
    for k in _containers.keys() do
      match _containers.get(k)
      | let c: _Container box => arr.push(_clone_container(c))
      end
    end
    arr

  fun _insert_result(r: BitSet ref, c: _Container) =>
    """
    Insert a container into the result BitSet's ART.
    """
    r._containers.insert(c.get_base(), c)

  // - Set algebra (in-place, mutating ref methods) -----------------------------

  fun ref union(that: BitSet box) =>
    """
    Add all elements from `that` into this set. Uses a two-pointer merge over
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
          result.push(tc); i = i + 1
        elseif tb > ob then
          result.push(oc); j = j + 1
        else
          let merged = tc.op_or(oc)
          if not merged.is_empty() then result.push(merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end; i = i + 1
    end
    while j < that_cs.size() do
      try result.push(that_cs(j)?) end; j = j + 1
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
          if not merged.is_empty() then result.push(merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    _replace_containers(result)

  fun ref difference(that: BitSet box) =>
    """
    Symmetric difference: flip each element from `that` in this set. Uses a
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
          result.push(tc); i = i + 1
        elseif tb > ob then
          result.push(oc); j = j + 1
        else
          let merged = tc.op_xor(oc)
          if not merged.is_empty() then result.push(merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end; i = i + 1
    end
    while j < that_cs.size() do
      try result.push(that_cs(j)?) end; j = j + 1
    end
    _replace_containers(result)

  fun ref remove(that: BitSet box) =>
    """
    Remove all elements of `that` from this set (set subtraction). Uses a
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
          result.push(tc); i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and_not(oc)
          if not merged.is_empty() then result.push(merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try result.push(this_cs(i)?) end; i = i + 1
    end
    _replace_containers(result)

  // - Set algebra (copying, return new BitSet) ---------------------------------

  fun op_or(that: BitSet box): BitSet^ =>
    """
    Union: elements in this or that. Uses a two-pointer merge with
    container-level bulk operations.
    """
    let r = BitSet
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
          _insert_result(r, tc); i = i + 1
        elseif tb > ob then
          _insert_result(r, oc); j = j + 1
        else
          let merged = tc.op_or(oc)
          if not merged.is_empty() then _insert_result(r, merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(r, this_cs(i)?) end; i = i + 1
    end
    while j < that_cs.size() do
      try _insert_result(r, that_cs(j)?) end; j = j + 1
    end
    r

  fun op_and(that: BitSet box): BitSet^ =>
    """
    Intersection: elements in both this and that. Uses a two-pointer merge with
    container-level bulk operations.
    """
    let r = BitSet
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
          if not merged.is_empty() then _insert_result(r, merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    r

  fun op_xor(that: BitSet box): BitSet^ =>
    """
    Symmetric difference: elements in this or that but not both. Uses a
    two-pointer merge with container-level bulk operations.
    """
    let r = BitSet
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
          _insert_result(r, tc); i = i + 1
        elseif tb > ob then
          _insert_result(r, oc); j = j + 1
        else
          let merged = tc.op_xor(oc)
          if not merged.is_empty() then _insert_result(r, merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(r, this_cs(i)?) end; i = i + 1
    end
    while j < that_cs.size() do
      try _insert_result(r, that_cs(j)?) end; j = j + 1
    end
    r

  fun without(that: BitSet box): BitSet^ =>
    """
    Elements in this but not in that (set subtraction). Uses a two-pointer
    merge with container-level bulk operations.
    """
    let r = BitSet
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
          _insert_result(r, tc); i = i + 1
        elseif tb > ob then
          j = j + 1
        else
          let merged = tc.op_and_not(oc)
          if not merged.is_empty() then _insert_result(r, merged) end
          i = i + 1; j = j + 1
        end
      end
    end
    while i < this_cs.size() do
      try _insert_result(r, this_cs(i)?) end; i = i + 1
    end
    r

  // - Predicates ---------------------------------------------------------------

  fun eq(that: BitSet box): Bool =>
    """
    Returns `true` if both sets contain exactly the same elements.
    """
    if size() != that.size() then return false end
    for index in keys() do
      if not that.contains(index) then return false end
    end
    true

  fun ne(that: BitSet box): Bool =>
    """
    Returns `true` if the sets differ.
    """
    not eq(that)

  fun le(that: BitSet box): Bool =>
    """
    Returns `true` if every element in this is also in `that` (subset or equal).
    """
    for index in keys() do
      if not that.contains(index) then return false end
    end
    true

  fun lt(that: BitSet box): Bool =>
    """
    Returns `true` if this is a strict subset of `that`.
    """
    (size() < that.size()) and le(that)

  fun ge(that: BitSet box): Bool =>
    """
    Returns `true` if `that` is a subset of this (superset or equal).
    """
    that.le(this)

  fun gt(that: BitSet box): Bool =>
    """
    Returns `true` if this is a strict superset of `that`.
    """
    that.lt(this)

  fun intersects(that: BitSet box): Bool =>
    """
    Returns `true` if at least one element is common to both sets.
    """
    for index in keys() do
      if that.contains(index) then return true end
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
  let _forward: Bool
  var _ci: USize
    """Current container index."""
  var _current_iter: Iterator[USize]
    """Iterator for the current container (forward mode)."""
  var _reverse_keys: Array[USize]
    """Collected keys in reverse for backward mode."""
  var _ri: USize
    """Current index into `_reverse_keys` (backward mode)."""

  new create(bs: BitSet box, forward: Bool = true) =>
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
        if it.has_next() then return it end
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
    if _forward then
      if _current_iter.has_next() then
        return true
      end
      _ci = _ci + 1
      while _ci < _containers.size() do
        try
          _current_iter = _containers(_ci)?.keys()
          if _current_iter.has_next() then return true end
        end
        _ci = _ci + 1
      end
      false
    else
      if _ri < _reverse_keys.size() then
        return true
      end
      _load_prev_reverse()
      _ri < _reverse_keys.size()
    end

  fun ref next(): USize ? =>
    if _forward then
      _current_iter.next()?
    else
      let v = _reverse_keys(_ri)?
      _ri = _ri + 1
      v
    end


class _EmptyUSizeIterator is Iterator[USize]
  """Sentinel empty iterator."""
  fun ref has_next(): Bool => false
  fun ref next(): USize ? => error
