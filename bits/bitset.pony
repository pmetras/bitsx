use "debug"

use "../stdlib/algorithms"
use "../stdlib/assert"

type _Container is (_BitArray | _BitRange)
  """
  The types of bit containers that the current `BitSet` implementation is able to
  manage.

  TODO: Add `_BitRLE` type with run-length encoding of bits later.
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

  let _containers: Array[_Container] ref
    """
    The collection of containers whose union constitutes the bits in the `BitSet`.
    """

  new create() =>
    """
    Construct a new empty `BitSet`.
    """
    _containers = Array[_Container].create()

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
    else
      Debug("[BitSet._new_container] Invalid type of container. Returning _BitArray for now...")
      _BitArray.create(base)
    end

  fun _get_containers(): this->Array[_Container] =>
    """
    Package-private accessor for the containers array. Used by iterators.
    """
    _containers

  fun _get_container(base: USize): ((this->_Container | None), Bool) =>
    """
    Get the container with key `base` from the collection of containers that
    constitutes the `BitSet`. It returns the container if found, and sets `_2`
    to `true`. Else `_2` is `false`, when the container is not present.
    """
    match BinarySearch.apply[USize, _Container](base, _containers, {(c: box->_Container): USize => c.get_base()})
    | (let loc: USize, true) =>
      // Container present
      try
        Assert(loc < _containers.size(),
              "[BitSet._get_container] Invalid container location (" + loc.string() +
              ") for container with base = " + base.string(),
              true)?
        (_containers(loc)?, true)
      else
        (None, false)
      end
    else
      // Container not present in collection
      (None, false)
    end

  fun ref _store_container(container: _Container): ((_Container | None), USize) =>
    """
    Stores the given `container` into the set of containers of the `BitSet`,
    replacing eventually the previous container. If the container did not exist
    in the containers collection, it is inserted. Returns the container and
    where it has been stored (its `loc` index) as an optimization.
    """
    let base = container.get_base()
    (let loc: USize, let found: Bool) = BinarySearch.apply[USize, _Container](base, _containers, {(c: box->_Container): USize => c.get_base()})
    if found then
      // Container already exists into _containers: replace it
      try
        Assert(loc < _containers.size(),
              "[BitSet._store_container] Invalid container location (" + loc.string() +
              ") for container with base=" + base.string(),
              true)?
        let old_container = _containers(loc)? = container
        (old_container, loc)
      else
        (None, loc)
      end
    else
      // Container not present in _containers: add it to the collection
      try
        Assert(loc <= _containers.size(),
              "[BitSet._store_container] Invalid container location (" + loc.string() +
              ") for container with base=" + base.string(),
              true)?
        _containers.insert(loc, container)?
        (None, loc)
      else
        (None, loc)
      end
    end

  fun ref _delete_container(container: _Container) ? =>
    """
    Delete a container from the collection of containers of the `BitSet` because
    its last bit has been deleted. Raise an error if the `container` is not present
    in the containers. The deleted container is returned.
    """
    let base = container.get_base()
    (let loc: USize, let found: Bool) = BinarySearch.apply[USize, _Container](base, _containers, {(c: box->_Container): USize => c.get_base()})
    Assert(found,
          "[BitSet._delete_container] Container with base=" + base.string() +
          " not present in collection; can't remove it")?

    try
      Assert(loc < _containers.size(),
            "[BitSet._delete_container] Invalid container location (" + loc.string() +
            ") for container with base=" + base.string(),
            true)?
      _containers.delete(loc)?
    end

  fun ref _convert[C: _Container](container: _Container): _Container =>
    """
    Change the structure of the `container` parameter to become another type of
    container `C`.

    TODO: This naive implementation can probably be optimized depending on the
    types of source and destination.
    """
    let base = container.get_base()
    let result = _new_container[C](base)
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
    //else
    //  Debug("[BitSet._restructure] Unknown type of bit container. Change the code source")
    end
    container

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
    for container in _containers.values() do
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
    Deep copy of the `BitSet`.
    """
    let r = BitSet
    for index in keys() do
      r.set(index)
    end
    r

  // - Set algebra (in-place, mutating ref methods) -----------------------------

  fun ref union(that: BitSet box) =>
    """
    Add all elements from `that` into this set.
    """
    for index in that.keys() do
      set(index)
    end

  fun ref intersect(that: BitSet box) =>
    """
    Remove elements not in `that`. After this, only elements present in both
    sets remain.
    """
    let to_remove = Array[USize]
    for index in keys() do
      if not that.contains(index) then
        to_remove.push(index)
      end
    end
    for index in to_remove.values() do
      unset(index)
    end

  fun ref difference(that: BitSet box) =>
    """
    Symmetric difference: flip each element from `that` in this set.
    """
    for index in that.keys() do
      flip(index)
    end

  fun ref remove(that: BitSet box) =>
    """
    Remove all elements of `that` from this set (set subtraction).
    """
    for index in that.keys() do
      unset(index)
    end

  // - Set algebra (copying, return new BitSet) ---------------------------------

  fun op_or(that: BitSet box): BitSet^ =>
    """
    Union: elements in this or that.
    """
    let r = clone()
    r.union(that)
    r

  fun op_and(that: BitSet box): BitSet^ =>
    """
    Intersection: elements in both this and that.
    """
    let r = BitSet
    for index in keys() do
      if that.contains(index) then r.set(index) end
    end
    r

  fun op_xor(that: BitSet box): BitSet^ =>
    """
    Symmetric difference: elements in this or that but not both.
    """
    let r = clone()
    r.difference(that)
    r

  fun without(that: BitSet box): BitSet^ =>
    """
    Elements in this but not in that (set subtraction).
    """
    let r = clone()
    r.remove(that)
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
  Iterator that chains the `keys()` iterators from each container in a `BitSet`,
  yielding all set bit indices in order (forward or backward).
  """

  let _keys: Array[USize]
  var _index: USize

  new create(bs: BitSet box, forward: Bool = true) =>
    // Collect all keys eagerly so we don't hold a reference to the containers
    // during potential mutation, and to support both forward and reverse order.
    _keys = Array[USize]
    let containers = bs._get_containers()
    if forward then
      var ci: USize = 0
      while ci < containers.size() do
        try
          for k in containers(ci)?.keys() do
            _keys.push(k)
          end
        end
        ci = ci + 1
      end
    else
      // Reverse: iterate containers from last to first, keys in each from
      // last to first (keys within a container are already ascending, so
      // we reverse them).
      if containers.size() > 0 then
        var ci = containers.size()
        repeat
          ci = ci - 1
          try
            let container_keys = Array[USize]
            for k in containers(ci)?.keys() do
              container_keys.push(k)
            end
            // Add in reverse order
            if container_keys.size() > 0 then
              var ki = container_keys.size()
              repeat
                ki = ki - 1
                try _keys.push(container_keys(ki)?) end
              until ki == 0 end
            end
          end
        until ci == 0 end
      end
    end
    _index = 0

  fun ref has_next(): Bool =>
    _index < _keys.size()

  fun ref next(): USize ? =>
    let v = _keys(_index)?
    _index = _index + 1
    v
