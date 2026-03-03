use "debug"

use "../stdlib/algorithms"
use "../stdlib/collections"
use "../stdlib/assert"

class ref _BitRLE
  """
  A `_BitRLE` is a run-length encoded container used by `BitSet`.

  It stores a sorted array of non-overlapping runs, where each tuple
  `(start, length)` represents the half-open interval `[start, start + length)`
  within the container's 16-bit offset space. This is efficient for workloads
  with long consecutive runs of set bits.

  The container covers the interval `[2^16 * _base, 2^16 * (_base + 1))`.
  """

  let _base: USize
    """
    The base index of the interval that this container covers.
    """

  embed _runs: Array[(U16, USize)]
    """
    Sorted array of non-overlapping `(start, length)` run tuples.
    Each run represents set bits in `[start, start + length)` relative to the
    container's base offset.
    """

  new ref create(base: USize) =>
    """
    Create an empty `_BitRLE` for bits in interval
    `[2^16 * base, 2^16 * (base + 1))`.
    """
    _base = base
    _runs = Array[(U16, USize)].create()


  fun _ensure(index: USize) =>
    """
    Checks that the `index` is within this container's interval.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    ifdef debug then
      try
        Assert((index >= _Bits.get_index(_base, 0)) and
              (index < _Bits.get_index(_base + 1, 0)),
              "[_BitRLE._ensure] Can't access bit with index " + index.string() +
              " in _BitRLE interval [" + _Bits.get_index(_base, 0).string() + ", " +
              _Bits.get_index(_base + 1, 0).string() + "). Check the code...",
              true)?
      end
    end


  fun get_base(): USize =>
    """
    Get the base of interval `[2^16 * _base, 2^16 * (_base + 1))` that is used
    to store the bits.
    """
    _base


  fun size(): USize =>
    """
    Returns the number of runs stored.
    """
    _runs.size()


  fun cardinality(): USize =>
    """
    Returns the total number of set bits across all runs.
    """
    var total: USize = 0
    for run in _runs.values() do
      total = total + run._2
    end
    total


  fun is_empty(): Bool =>
    """
    Is the `_BitRLE` container empty?
    """
    _runs.size() == 0


  fun min(): USize ? =>
    """
    Returns the index of the lowest bit set in the `_BitRLE`. If empty, raises an error.
    """
    _Bits.get_index(_base, _runs(0)?._1)


  fun max(): USize ? =>
    """
    Returns the index of the highest bit set in the `_BitRLE`. If empty, raises an error.
    """
    let last_run = _runs(_runs.size() - 1)?
    _Bits.get_index(_base, ((last_run._1.usize() + last_run._2) - 1).u16())


  fun apply(index: USize): Bool =>
    """
    Returns `true` if the bit at `index` is set.
    """
    _ensure(index)
    let rel = _Bits.get_rel_index(index)
    _contains_rel(rel)


  fun _contains_rel(rel: U16): Bool =>
    """
    Check if relative index `rel` falls within any run.
    """
    (let _: USize, let found: Bool) = _find_run(rel)
    found


  fun _find_run(rel: U16): (USize, Bool) =>
    """
    Binary search for a run containing `rel`. Returns `(index, true)` if `rel`
    falls exactly on a run start, or `(insertion_point, false)` for the position
    where a new run starting at `rel` would be inserted.

    To check containment, also check if `rel` is within the run at
    `insertion_point - 1`.
    """
    if _runs.size() == 0 then
      return (0, false)
    end

    var lo: USize = 0
    var hi: USize = _runs.size()
    while lo < hi do
      let mid = lo + ((hi - lo) / 2)
      try
        let run = _runs(mid)?
        if rel < run._1 then
          hi = mid
        elseif rel.usize() >= (run._1.usize() + run._2) then
          lo = mid + 1
        else
          // rel is within this run
          return (mid, true)
        end
      else
        return (lo, false)
      end
    end
    (lo, false)


  fun ref set(index: USize): Bool =>
    """
    Set the bit at `index`. Returns the previous value.
    """
    _ensure(index)
    let rel = _Bits.get_rel_index(index)
    (let i: USize, let found: Bool) = _find_run(rel)
    if found then
      true  // Already set
    else
      _insert_and_merge(i, rel)
      false
    end


  fun ref _insert_and_merge(pos: USize, rel: U16) =>
    """
    Insert a new single-bit run at position `pos` and merge with adjacent runs
    if they are contiguous.
    """
    var start: U16 = rel
    var length: USize = 1
    var merge_left = false
    var merge_right = false

    // Check if we can extend the previous run
    if pos > 0 then
      try
        let prev = _runs(pos - 1)?
        let prev_end = prev._1.usize() + prev._2
        if prev_end == rel.usize() then
          // Extend previous run
          start = prev._1
          length = prev._2 + 1
          merge_left = true
        end
      end
    end

    // Check if we can merge with the next run
    if pos < _runs.size() then
      try
        let next_run = _runs(pos)?
        if (start.usize() + length) == next_run._1.usize() then
          length = length + next_run._2
          merge_right = true
        end
      end
    end

    // Apply the merges
    if merge_left and merge_right then
      try
        _runs(pos - 1)? = (start, length)
        _runs.delete(pos)?
      end
    elseif merge_left then
      try _runs(pos - 1)? = (start, length) end
    elseif merge_right then
      try _runs(pos)? = (start, length) end
    else
      try _runs.insert(pos, (start, length))? end
    end


  fun ref unset(index: USize): Bool =>
    """
    Clear the bit at `index`. Returns the previous value.
    """
    _ensure(index)
    let rel = _Bits.get_rel_index(index)
    (let i: USize, let found: Bool) = _find_run(rel)
    if found then
      // Bit is set; need to split/shrink the run
      try
        let run = _runs(i)?
        let run_start = run._1
        let run_len = run._2

        if run_len == 1 then
          _runs.delete(i)?
        elseif rel == run_start then
          _runs(i)? = (run_start + 1, run_len - 1)
        elseif rel.usize() == ((run_start.usize() + run_len) - 1) then
          _runs(i)? = (run_start, run_len - 1)
        else
          let left_len = rel.usize() - run_start.usize()
          let right_start = rel + 1
          let right_len = (run_start.usize() + run_len) - right_start.usize()
          _runs(i)? = (run_start, left_len)
          _runs.insert(i + 1, (right_start, right_len))?
        end
      end
      false
    else
      true  // Bit was not set
    end


  fun ref flip(index: USize): Bool =>
    """
    Flip the bit at `index`. Returns the previous value.
    """
    if apply(index) then
      unset(index)
      true
    else
      set(index)
      false
    end


  fun ref set_range(from: USize, to: USize) =>
    """
    Set all bits in the open range `[from, to)`.
    """
    if from >= to then
      return
    end

    _ensure(from)
    _ensure(to - 1)
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from = (from - base_offset).u16()
    let rel_to = (to - base_offset).usize()
    _set_range_rel(rel_from, rel_to)


  fun ref _set_range_rel(from: U16, to: USize) =>
    """
    Set all bits in relative range `[from, to)`. Merges overlapping runs.
    """
    if from.usize() >= to then
      return
    end

    // Find the first run that could overlap or be adjacent
    var start_idx: USize = 0
    var end_idx: USize = 0
    var new_start: U16 = from
    var new_end: USize = to

    // Find first run that ends at or after `from`
    var i: USize = 0
    while i < _runs.size() do
      try
        let run = _runs(i)?
        let run_end = run._1.usize() + run._2
        if run_end >= from.usize() then
          start_idx = i
          if run._1 < new_start then
            new_start = run._1
          end
          break
        end
      end
      i = i + 1
    end
    if i == _runs.size() then
      // All runs end before `from`; just append
      try _runs.insert(_runs.size(), (from, to - from.usize()))? end
      return
    end

    // Find last run that starts at or before `to`
    end_idx = start_idx
    while end_idx < _runs.size() do
      try
        let run = _runs(end_idx)?
        if run._1.usize() > to then break end
        let run_end = run._1.usize() + run._2
        if run_end > new_end then
          new_end = run_end
        end
        end_idx = end_idx + 1
      else
        break
      end
    end

    // Replace runs[start_idx..end_idx) with a single merged run
    // Delete from end to start to avoid index shifting issues
    if end_idx > start_idx then
      var d = end_idx
      repeat
        d = d - 1
        try _runs.delete(d)? end
      until d == start_idx end
    end
    try _runs.insert(start_idx, (new_start, new_end - new_start.usize()))? end


  fun ref unset_range(from: USize, to: USize) =>
    """
    Clear all bits in the open range `[from, to)`.
    """
    if from >= to then
      return
    end
    if _runs.size() == 0 then
      return
    end

    _ensure(from)
    _ensure(to - 1)
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from = (from - base_offset).u16()
    let rel_to = (to - base_offset).usize()
    _unset_range_rel(rel_from, rel_to)


  fun ref _unset_range_rel(from: U16, to: USize) =>
    """
    Clear all bits in relative range `[from, to)`.
    """
    if from.usize() >= to then
      return
    end

    let result = Array[(U16, USize)](_runs.size())
    for run in _runs.values() do
      let rs = run._1.usize()
      let re = rs + run._2

      if (re <= from.usize()) or (rs >= to) then
        // Run entirely outside the unset range: keep
        result.push(run)
      else
        // Run overlaps with unset range
        if rs < from.usize() then
          // Left portion survives
          result.push((rs.u16(), from.usize() - rs))
        end
        if re > to then
          // Right portion survives
          result.push((to.u16(), re - to))
        end
        // Middle portion is removed
      end
    end

    _runs.clear()
    _runs.append(result)


  fun ref flip_range(from: USize, to: USize) =>
    """
    Flip all bits in the open range `[from, to)`.
    """
    if from >= to then
      return
    end

    _ensure(from)
    _ensure(to - 1)
    let base_offset = _Bits.get_index(_base, 0)
    let rel_from = (from - base_offset).u16()
    let rel_to = (to - base_offset).usize()

    // Flip = XOR with a full range. Build result by scanning through runs
    // and the flip range simultaneously.
    let result = Array[(U16, USize)](_runs.size() + 1)
    var pos: USize = rel_from.usize()
    var ri: USize = 0

    // First, copy runs entirely before the flip range
    while ri < _runs.size() do
      try
        let run = _runs(ri)?
        let re = run._1.usize() + run._2
        if re <= rel_from.usize() then
          result.push(run)
          ri = ri + 1
        else
          break
        end
      else
        break
      end
    end

    // Process the flip range
    while pos < rel_to do
      // Get next run that overlaps or is after pos
      if ri < _runs.size() then
        try
          let run = _runs(ri)?
          let rs = run._1.usize()
          let re = rs + run._2

          if rs >= rel_to then
            // Run starts after flip range: add remaining flip as a run
            result.push((pos.u16(), rel_to - pos))
            pos = rel_to
          elseif rs > pos then
            // Gap before this run: flip adds bits
            let gap_end = rs.min(rel_to)
            result.push((pos.u16(), gap_end - pos))
            pos = gap_end
          else
            // Run starts at or before pos
            let overlap_start = pos.max(rs)
            let overlap_end = re.min(rel_to)
            // The overlapping part is flipped OFF

            // If run started before flip range, keep the pre-flip portion
            if (rs < rel_from.usize()) and (result.size() == 0) then
              // This case was handled above
              None
            end

            pos = overlap_end

            // If run extends beyond flip range, keep the post-flip portion
            if re > rel_to then
              result.push((rel_to.u16(), re - rel_to))
            end
            ri = ri + 1
          end
        else
          break
        end
      else
        // No more runs: rest of flip range becomes set
        result.push((pos.u16(), rel_to - pos))
        pos = rel_to
      end
    end

    // Copy remaining runs after flip range
    result.append(_runs, ri)

    _runs.clear()
    _runs.append(result)


  fun keys(): Iterator[USize] =>
    """
    Iterate over all set bit indices by expanding runs.
    """
    _BitRLEKeyIterator(this)


  fun _get_runs(): this->Array[(U16, USize)] =>
    """
    Get access to the runs from the package.
    """
    _runs


  // - Predicates ---------------------------------------------------------------

  fun is_subset(that: _Container box): Bool =>
    """
    Returns `true` if all bits set in `this` container are also set in `that`.
    """
    match that
    | let rle: _BitRLE box =>
      // Two-pointer merge on runs
      var i: USize = 0
      var j: USize = 0
      let this_runs = _runs
      let that_runs = rle._get_runs()
      
      while i < this_runs.size() do
        try
          let a = this_runs(i)?
          let a_start = a._1.usize()
          let a_end = a_start + a._2
          
          if j >= that_runs.size() then
            return false
          end
          
          let b = that_runs(j)?
          let b_start = b._1.usize()
          let b_end = b_start + b._2
          
          if a_start < b_start then
            return false
          elseif a_end <= b_end then
            // Run a is contained in run b (or ends at the same point)
            i = i + 1
            // We don't necessarily advance j because it might contain the next a run too
          else
            // a_end > b_end, we need to see if next b run covers the rest of a
            // Actually, in `BitSet`, runs are non-overlapping and non-adjacent.
            // So if a_end > b_end, then a CANNOT be contained in rle.
            return false
          end
        else
          break
        end
      end
      true
    | let ba: _BitArray box =>
      for k in keys() do
        if not ba(k) then return false end
      end
      true
    | let br: _BitRange box =>
      for k in keys() do
        if not br(k) then return false end
      end
      true
    end


  fun is_equal(that: _Container box): Bool =>
    """
    Returns `true` if both containers have the same bits set.
    """
    if cardinality() != that.cardinality() then
      return false
    end

    match that
    | let rle: _BitRLE box =>
      let that_runs = rle._get_runs()
      if _runs.size() != that_runs.size() then
        return false
      end

      var i: USize = 0
      while i < _runs.size() do
        try
          let a = _runs(i)?
          let b = that_runs(i)?
          if (a._1 != b._1) or (a._2 != b._2) then
            return false
          end
        end
        i = i + 1
      end
      true
    else
      is_subset(that)
    end


  fun intersects(that: _Container box): Bool =>
    """
    Returns `true` if at least one bit is set in both containers.
    """
    match that
    | let rle: _BitRLE box =>
      var i: USize = 0
      var j: USize = 0
      let this_runs = _runs
      let that_runs = rle._get_runs()
      while (i < this_runs.size()) and (j < that_runs.size()) do
        try
          let a = this_runs(i)?
          let b = that_runs(j)?
          let a_start = a._1.usize()
          let a_end = a_start + a._2
          let b_start = b._1.usize()
          let b_end = b_start + b._2
          
          if a_end <= b_start then
            i = i + 1
          elseif b_end <= a_start then
            j = j + 1
          else
            // Overlap!
            return true
          end
        end
      end
      false
    | let ba: _BitArray box =>
      ba.intersects(this)
    | let br: _BitRange box =>
      for k in keys() do
        if br(k) then
          return true
        end
      end
      false
    end


  fun clone_with_base(new_base: USize): _BitRLE ref^ =>
    """
    Create a deep copy of this `_BitRLE` but with a new base.
    """
    let twin = _BitRLE.create(new_base)
    twin._get_runs().append(_runs)
    twin


  fun clone(): _BitRLE ref^ =>
    """
    Create a deep copy of this `_BitRLE`.
    """
    let twin = _BitRLE.create(_base)
    twin._runs.append(_runs)
    twin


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
    Union of `this` container with `that`.
    """
    match that
    | let rle: _BitRLE box =>
      // Merge two sorted run arrays
      let result = _BitRLE.create(_base)

      // Simple approach: set all runs from both
      for r in _runs.values() do
        let abs_from = _Bits.get_index(_base, r._1)
        let abs_to = _Bits.get_index(_base, (r._1.usize() + r._2).u16())
        result.set_range(abs_from, abs_to)
      end
      for r_that in rle._get_runs().values() do
        let abs_from = _Bits.get_index(_base, r_that._1)
        let abs_to = _Bits.get_index(_base, (r_that._1.usize() + r_that._2).u16())
        result.set_range(abs_from, abs_to)
      end
      _maybe_convert(result)
    | let ba: _BitArray box =>
      let bm = _to_bitmap()
      bm.or_in_place(ba._to_bitmap())
      _wrap_bitmap(bm)
    | let br: _BitRange box =>
      let bm = _to_bitmap()
      bm.or_in_place(br._get_bitmap())
      _wrap_bitmap(bm)
    end


  fun op_and(that: _Container box): _Container =>
    """
    Intersection of `this` container with `that`.
    """
    match that
    | let rle: _BitRLE box =>
      // Intersect run arrays: two-pointer scan
      let result = _BitRLE.create(_base)
      var i: USize = 0
      var j: USize = 0
      let that_runs = rle._get_runs()
      while (i < _runs.size()) and (j < that_runs.size()) do
        try
          let a = _runs(i)?
          let b = that_runs(j)?
          let a_start = a._1.usize()
          let a_end = a_start + a._2
          let b_start = b._1.usize()
          let b_end = b_start + b._2
          let overlap_start = a_start.max(b_start)
          let overlap_end = a_end.min(b_end)
          if overlap_start < overlap_end then
            result._get_runs().push((overlap_start.u16(), overlap_end - overlap_start))
          end
          if a_end < b_end then
            i = i + 1
          else
            j = j + 1
          end
        else
          break
        end
      end
      _maybe_convert(result)
    | let ba: _BitArray box =>
      let bm = _to_bitmap()
      bm.and_in_place(ba._to_bitmap())
      _wrap_bitmap(bm)
    | let br: _BitRange box =>
      let bm = _to_bitmap()
      bm.and_in_place(br._get_bitmap())
      _wrap_bitmap(bm)
    end


  fun op_xor(that: _Container box): _Container =>
    """
    Symmetric difference of `this` container with `that`.
    """
    let bm = _to_bitmap()
    match that
    | let rle: _BitRLE box => bm.xor_in_place(rle._to_bitmap())
    | let ba: _BitArray box => bm.xor_in_place(ba._to_bitmap())
    | let br: _BitRange box => bm.xor_in_place(br._get_bitmap())
    end
    _wrap_bitmap(bm)


  fun op_and_not(that: _Container box): _Container =>
    """
    Subtraction: elements in `this` but not in `that`.
    """
    match that
    | let rle: _BitRLE box =>
      // Remove that's runs from this
      let result = clone()
      for r_that in rle._get_runs().values() do
        let abs_from = _Bits.get_index(_base, r_that._1)
        let abs_to = _Bits.get_index(_base, (r_that._1.usize() + r_that._2).u16())
        result.unset_range(abs_from, abs_to)
      end
      _maybe_convert(result)
    | let ba: _BitArray box =>
      let bm = _to_bitmap()
      bm.and_not_in_place(ba._to_bitmap())
      _wrap_bitmap(bm)
    | let br: _BitRange box =>
      let bm = _to_bitmap()
      bm.and_not_in_place(br._get_bitmap())
      _wrap_bitmap(bm)
    end


  fun _to_bitmap(): BitMap ref^ =>
    """
    Convert this RLE container to a dense `BitMap`.
    """
    let low = _Bits.get_index(_base, 0)
    let high = _Bits.get_index(_base + 1, 0)
    let bm = BitMap.create(low, high)
    for run in _runs.values() do
      let abs_from = _Bits.get_index(_base, run._1)
      let abs_to = _Bits.get_index(_base, (run._1.usize() + run._2).u16())
      bm.set_range_in_place(abs_from, abs_to)
    end
    bm


  fun _maybe_convert(rle: _BitRLE ref): _Container =>
    """
    Check if an RLE result should be converted to a different container type.
    """
    let card = rle.cardinality()
    let num_runs = rle._runs.size()
    if (card < _Bits.bitarray_max_capacity()) and
       (num_runs >= (card / 2)) then
      // Better as _BitArray. Runs are already sorted so expand each run by
      // pushing relative indices directly, bypassing binary search.
      let ba = _BitArray.create(rle._base, card)
      for r in rle._runs.values() do
        var rel = r._1.usize()
        let rel_end = rel + r._2
        while rel < rel_end do
          ba._push_sorted(rel.u16())
          rel = rel + 1
        end
      end
      ba
    elseif (card >= _Bits.bitarray_max_capacity()) and
           (num_runs > _Bits.bitrle_max_runs()) then
      // Better as _BitRange. Use run-level set_range for word-level efficiency
      // instead of flipping individual bits.
      let br = _BitRange.create(rle._base)
      for r_inner in rle._runs.values() do
        let abs_from = _Bits.get_index(rle._base, r_inner._1)
        let abs_to = _Bits.get_index(rle._base, (r_inner._1.usize() + r_inner._2).u16())
        br.set_range(abs_from, abs_to)
      end
      br
    else
      rle
    end


  fun _wrap_bitmap(bm: BitMap ref): _Container =>
    """
    Wrap a BitMap result in the appropriate container type.
    """
    let card = bm.cardinality()
    if card < _Bits.bitarray_max_capacity() then
      // Keys are emitted in ascending order so push directly without binary search.
      let ba = _BitArray.create(_base, card)
      for k in bm.keys() do
        ba._push_sorted(_Bits.get_rel_index(k))
      end
      ba
    else
      // Check if RLE would be efficient
      let num_runs = _count_runs(bm)
      if num_runs <= _Bits.bitrle_max_runs() then
        let rle = _BitRLE.create(_base)
        _bitmap_to_runs(bm, rle)
        rle
      else
        let br = _BitRange.create(_base)
        br._copy_from_bitmap(bm)
        br
      end
    end


  fun _count_runs(bm: BitMap box): USize =>
    """
    Count the number of contiguous runs of set bits in `bm`.
    """
    var count: USize = 0
    var in_run = false
    let base_offset = _Bits.get_index(_base, 0)
    var prev_rel: USize = 0
    for key in bm.keys() do
      let rel = key - base_offset
      if in_run and (rel == (prev_rel + 1)) then
        prev_rel = rel
      else
        count = count + 1
        in_run = true
        prev_rel = rel
      end
    end
    count


  fun _bitmap_to_runs(bm: BitMap box, rle: _BitRLE ref) =>
    """
    Convert a bitmap's set bits into runs in the RLE container.
    """
    var run_start: U16 = 0
    var run_len: USize = 0
    var in_run = false
    let base_offset = _Bits.get_index(_base, 0)
    for key in bm.keys() do
      let rel = (key - base_offset).u16()
      if in_run and (rel.usize() == (run_start.usize() + run_len)) then
        run_len = run_len + 1
      else
        if in_run then
          rle._get_runs().push((run_start, run_len))
        end
        run_start = rel
        run_len = 1
        in_run = true
      end
    end
    if in_run then
      rle._get_runs().push((run_start, run_len))
    end


class _BitRLEKeyIterator is Iterator[USize]
  """
  Iterator that expands runs from a `_BitRLE` container into individual
  bit indices.
  """

  let _runs: Array[(U16, USize)] box
    """
    The runs of the `_BitRLE` container.
    """

  let _base: USize
    """
    The base offset of the `_BitRLE` container.
    """

  var _run_idx: USize
    """
    The index in the `_runs` array.
    """

  var _pos_in_run: USize
    """
    The position of the iterator within the current run.
    """

  new create(rle: _BitRLE box) =>
    """
    Create the new iterator over the `_BitRLE` container.
    """
    _runs = rle._get_runs()
    _base = rle.get_base()
    _run_idx = 0
    _pos_in_run = 0


  fun ref has_next(): Bool =>
    """
    Is there another bit in the `_BitRLE` container?
    """
    if _run_idx < _runs.size() then
      try
        let run = _runs(_run_idx)?
        _pos_in_run < run._2
      else
        false
      end
    else
      false
    end


  fun ref next(): USize ? =>
    """
    Get the next bit set index from the iterator.
    """
    let run = _runs(_run_idx)?
    let rel = (run._1.usize() + _pos_in_run).u16()
    let result = _Bits.get_index(_base, rel)
    _pos_in_run = _pos_in_run + 1
    if _pos_in_run >= run._2 then
      _run_idx = _run_idx + 1
      _pos_in_run = 0
    end
    result
