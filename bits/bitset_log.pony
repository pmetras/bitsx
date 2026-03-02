class ref BitSetLog
  """
  Basic logger to collect `BitSet` container lifecycle events for post-run analysis.

  Pass a `BitSetLog` to `BitSet.create` to record every container allocation
  and type-conversion as a CSV row:

  ```pony
  let log = BitSetLog
  let bs = BitSet(0, log)
  // ... use bs ...
  log.print_csv(env.out)
  ```

  CSV output columns:
  - `seq`: monotonically increasing event index
  - `op`: `CREATE`, `CONVERT`, or `DELETE`
  - `base`: container interval index (`bit_index >> 16`)
  - `from_type`: source container type; empty for `CREATE`
  - `to_type`: destination container type; empty for `DELETE`
  - `cardinality`: number of set bits in the container at the time of the event
  - `trigger`: the `BitSet` method that triggered the event
  """

  let _events: Array[String]
    """
    Array to accumulate log lines.
    """

  new create() =>
    """
    Initialize the new `BitSetLog`
    """
    _events = Array[String]


  fun ref log_create(base: USize, to_type: String, cardinality: USize, trigger: String) =>
    """
    Record a container creation event.
    `to_type` is the type of the newly created container.
    `cardinality` is the number of bits set immediately after creation.
    """
    _record("CREATE", base, "", to_type, cardinality, trigger)


  fun ref log_convert(base: USize, from_type: String, to_type: String, cardinality: USize, trigger: String) =>
    """
    Record a container type-conversion event.
    `cardinality` is measured on the source container before conversion.
    """
    _record("CONVERT", base, from_type, to_type, cardinality, trigger)


  fun ref log_delete(base: USize, from_type: String, trigger: String) =>
    """
    Record a container deletion event (container became empty).
    """
    _record("DELETE", base, from_type, "", 0, trigger)


  fun ref _record(op: String, base: USize, from_type: String, to_type: String, cardinality: USize, trigger: String) =>
    """
    Create the event log line in CSV format and log it in `_events`.
    """
    let csv_line = _events.size().string() + "," +
                    op + "," +
                    base.string() + "," +
                    from_type + "," +
                    to_type + "," +
                    cardinality.string() + "," +
                    trigger
    _events.push(consume csv_line)


  fun box print_csv(out: OutStream) =>
    """
    Write all recorded events to `out` in CSV format, preceded by a header row.
    """
    out.print("seq,op,base,from_type,to_type,cardinality,trigger")
    for event in _events.values() do
      out.print(event)
    end


  fun box size(): USize =>
    """
    Number of events recorded so far.
    """
    _events.size()
