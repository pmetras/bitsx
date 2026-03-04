"""
Finding prime numbers using [Eratosthenes sieve](https://en.wikipedia.org/wiki/Sieve_of_Eratosthenes).
This method is not specially optimized but is using a set of bits to mark numbers
as prime or not.

See example [Eratosthenes BitMap](../eratosthenes_bitmap/) for the same code using
the `BitMap` data structure.

This implementation unset a bit when the corresponding integer is a composed.
This is not efficient with the `BitSet` data structure that needs to be initialized
with all bit sets, but it respects how the Eratosthenes algorithm is explained
to children. It would be worth comparing with the reverse, where composed numbers
are set and primes are the unset bits.
"""

use "collections"

use "../../bitsx"

// Force the garbage collector to reclaim memory freed by BitSet container
// transformations (e.g. _BitRange → _BitArray) before the next allocation.
use @pony_ctx[Pointer[None]]()
use @pony_triggergc[None](ctx: Pointer[None])

actor Main
  let _n: USize
  let _sieve: BitSet

  new create(env: Env) =>
    """
    This example uses the sieve of Eratosthenes to find prime numbers. It reads
    the upper limit for the search from the command line or uses 1_000_000_000
    as default. It creates a `BitSet` of that size (the `_sieve) and
    initialize it to `true`, meaning that by default all numbers are prime. Then
    if scans all the number in the sieve, starting from 2 up to the square root
    of the upper limit: when the number considered is is set as prime (`true`)
    in the sieve, then all its multiples are not: they are set to `false`.
    When the scan of all numbers has completed, the numbers in the sieve that
    remain at `true` are prime. The program prints the number of primes found
    and the 10 first and 10 last primes from the sieve.
    """
    _n = try
        env.args(1)?.usize()?
      else
        1_000_000
      end
    env.out.print("Finding all prime numbers < " + _n.string())

    // Create the sieve that will contain all considered numbers
    _sieve = BitSet(_n)
    // At start, we consider that all numbers are primes, but 0 and 1
    _sieve.set_range_in_place(0, _n)
    _sieve.unset(0)
    _sieve.unset(1)

    // We need to consider multiples until the square root of `n`.
    let sqr = _n.f32().sqrt().usize()
    for i in Range(2, sqr + 1) do
      if _sieve(i) then
        // If `i` is prime, then all multiples of `i` are not prime.
        for j in Range(i + i, _n, i) do
          _sieve.unset(j)
        end
        @pony_triggergc(@pony_ctx())  // hint GC after each prime's sweep
      end
    end

    // Print number of primes found
    env.out.print("Found " + _sieve.cardinality().string() + " primes < " + _n.string())

    env.out.print("First and last values are:")
    // Print 10 first primes
    var count: USize = 0
    for i in _sieve.keys() do
      env.out.write(i.string())
      if count > 10 then
        break
      else
        count = count + 1
      end
      env.out.write(", ")
    end
    env.out.write(" ... ")
    // Print 10 last primes in the range
    let buffer = Array[USize]
    count = 0
    for i in _sieve.keys(false) do
      buffer.unshift(i)
      if count > 10 then
        break
      else
        count = count + 1
      end
    end
    for (k, v) in buffer.pairs() do
      if k < (buffer.size() - 1) then
        env.out.write(v.string() + ", ")
      else
        env.out.print(v.string())
      end
    end
