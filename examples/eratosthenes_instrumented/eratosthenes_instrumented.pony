"""
Instrumented Eratosthenes sieve using `BitSetLog` to record every container
allocation and type-conversion as CSV rows.

This is the same algorithm as [Eratosthenes](../eratosthenes/): all numbers
start as prime (`true`) and composites are marked `false`. The interesting
difference is the attached `BitSetLog` that records every `CREATE`, `CONVERT`,
and `DELETE` event on the internal containers.

## Usage

    eratosthenes_instrumented [n]   (default n = 1_000_000)

Progress and summary lines are written to **stderr**.
The CSV event log is written to **stdout**, so you can redirect it:

    ./eratosthenes_instrumented 1000000 > log.csv 2>/dev/null

## CSV columns

| Column        | Description                                                        |
|---------------|--------------------------------------------------------------------|
| `seq`         | Event index (monotonically increasing)                             |
| `op`          | `CREATE`, `CONVERT`, or `DELETE`                                   |
| `base`        | Container interval index (`bit_index >> 16`, i.e. which 64 K slot)|
| `from_type`   | Source type: `BA` = BitArray, `BR` = BitRange, `RLE` = BitRLE     |
| `to_type`     | Destination type (empty for `DELETE`)                              |
| `cardinality` | Bit count at the time of the event                                 |
| `trigger`     | The `BitSet` method that caused the event                          |

## What to look for

A correct, oscillation-free sieve should show:
  - Exactly one `CREATE BR` per container (from `set_range` filling the sieve).
  - At most one `CONVERT BR→BA` per container (when the prime density in that
    interval drops below the 4,096-bit threshold as composites are removed).
  - No `CONVERT BA→BR` events (that would indicate oscillation).
  - Possible `DELETE` events for containers that become entirely composite.
"""

use "collections"

use "../../bitsx"

actor Main
  let _n: USize
  let _sieve: BitSet
  let _log: BitSetLog

  new create(env: Env) =>
    _n = try
        env.args(1)?.usize()?
      else
        1_000_000
      end
    env.err.print("Finding all prime numbers < " + _n.string())

    // Attach a BitSetLog to record every container event.
    _log = BitSetLog
    _sieve = BitSet(0, _log)

    // Initialise: all numbers start as prime, except 0 and 1.
    _sieve.set_range_in_place(0, _n)
    _sieve.unset(0)
    _sieve.unset(1)

    // Mark composites.
    let sqr = _n.f32().sqrt().usize()
    for i in Range(2, sqr + 1) do
      if _sieve(i) then
        for j in Range(i + i, _n, i) do
          _sieve.unset(j)
        end
      end
    end

    env.err.print(
      "Found " + _sieve.cardinality().string() + " primes < " + _n.string())
    env.err.print(
      "Container events recorded: " + _log.size().string())
    env.err.print("Writing CSV to stdout...")

    // Emit the CSV log to stdout so the user can redirect it to a file.
    _log.print_csv(env.out)
