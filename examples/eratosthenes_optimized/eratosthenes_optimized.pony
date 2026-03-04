"""
Finding prime numbers using [Eratosthenes sieve](https://en.wikipedia.org/wiki/Sieve_of_Eratosthenes).
This method is not specially optimized but is using a set of bits to mark numbers
as prime or not.

See example [Eratosthenes](../eratosthenes/) for the same code marking primes
instead of composites, and [Eratosthenes BitMap](../eratosthenes_bitmap/) for the
same code using the `BitMap` data structure.

This implementation sets a bit when the corresponding integer is composite.
Primes are integers in `[2, n)` that are not in the composites set.

This is more efficient with the `BitSet` data structure than the reverse approach
(where all numbers are initially marked as prime): the `BitSet` starts empty and
grows monotonically as composites are discovered, so containers only transition
from sparse `_BitArray` to dense `_BitRange` (never the reverse). This avoids
the oscillation at the `_BitArray`/`_BitRange` threshold that causes excessive
memory allocation.

Furthermore, the inner loop starts at `i * i` instead of `2 * i` because all
multiples of `i` smaller than `i * i` have already been marked composite by a
smaller prime factor.
"""

use "collections"

use "../../bitsx"

actor Main
  let _n: USize
  let _composites: BitSet

  new create(env: Env) =>
    """
    This example uses the sieve of Eratosthenes to find prime numbers. It reads
    the upper limit for the search from the command line or uses 1_000_000 as
    default. It creates an empty `BitSet` (`_composites`) and marks composite
    numbers by setting their bits. A number is prime when its bit is not set.
    The program prints the number of primes found and the 10 first and 10 last
    primes from the sieve.
    """
    _n = try
        env.args(1)?.usize()?
      else
        1_000_000
      end
    env.out.print("Finding all prime numbers < " + _n.string())

    // The composites set starts empty. A bit is set when the number is composite.
    _composites = BitSet

    // We need to consider multiples until the square root of `n`.
    let sqr = _n.f32().sqrt().usize()
    for i in Range(2, sqr + 1) do
      if not _composites(i) then
        // `i` is prime: mark all its multiples starting from `i * i`.
        // Smaller multiples of `i` have already been marked by smaller primes.
        var j = i * i
        while j < _n do
          _composites.set(j)
          j = j + i
        end
      end
    end

    // Print number of primes found: all integers in [2, n) not in _composites.
    let prime_count = (_n - 2) - _composites.cardinality()
    env.out.print("Found " + prime_count.string() + " primes < " + _n.string())

    env.out.print("First and last values are:")
    // Print 10 first primes
    var count: USize = 0
    for i in Range(2, _n) do
      if not _composites(i) then
        env.out.write(i.string())
        if count > 10 then
          break
        else
          count = count + 1
        end
        env.out.write(", ")
      end
    end
    env.out.write(" ... ")
    // Print 10 last primes in the range
    let buffer = Array[USize]
    count = 0
    var i: USize = _n - 1
    while i >= 2 do
      if not _composites(i) then
        buffer.unshift(i)
        if count > 10 then
          break
        else
          count = count + 1
        end
      end
      i = i - 1
    end
    for (k, v) in buffer.pairs() do
      if k < (buffer.size() - 1) then
        env.out.write(v.string() + ", ")
      else
        env.out.print(v.string())
      end
    end
