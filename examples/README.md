# Bits examples

This directory contains example programs that exert `bits` classes.

## Examples

- `tcp_packet`: Decode bits applying masks from a TCP packet.
- `eratosthenes`: Find prime numbers using Eratosthenes sieve algorithm. A `BitSet` sized to the number N given in parameter is initialized and all composite numbers up to N are unset in that `BitSet`. In the end what remains are the prime numbers inferior to N.
- `eratosthenes_bitmap`: The same program as `eratosthenes` but using a `BitMap` instead of a `BitSet`.
- `eratosthenes_optimized`: Again the same program as `eratosthenes`, using a `BitSet`, but that sets the composite numbers instead of unsetting them. That way, containers in the `BitSet` use mainly sparse data structures and allocates memory monotonously.
- `eratosthenes_instrumented`: This version of `eratosthenes` logs operations (creation, conversion, etc.) on `BitSet` containers on `stdout`. One can see how containers evolves while bits are set or unset into the `BitSet`.

## Memory management

You can use `/usr/bin/time` to get information about resources usage. Debug versions can use almost x50 more memory while being x5 times slower than release version.

```
$ /usr/bin/time build/release/eratosthenes_optimized 
Finding all prime numbers < 1000000
Found 78498 primes < 1000000
First and last values are:
2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37 ... 999809, 999853, 999863, 999883, 999907, 999917, 999931, 999953, 999959, 999961, 999979, 999983
6.22user 0.03system 0:05.92elapsed 105%CPU (0avgtext+0avgdata 164224maxresident)k
0inputs+0outputs (0major+224minor)pagefaults 0swaps

$ /usr/bin/time build/debug/eratosthenes_optimized 
Finding all prime numbers < 1000000
Found 78498 primes < 1000000
First and last values are:
2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37 ... 999809, 999853, 999863, 999883, 999907, 999917, 999931, 999953, 999959, 999961, 999979, 999983
30.65user 1.47system 0:30.10elapsed 106%CPU (0avgtext+0avgdata 7327320maxresident)k
0inputs+0outputs (0major+642110minor)pagefaults 0swaps

$ /usr/bin/time build/release/eratosthenes
Finding all prime numbers < 1000000
Found 78498 primes < 1000000
First and last values are:
2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37 ... 999809, 999853, 999863, 999883, 999907, 999917, 999931, 999953, 999959, 999961, 999979, 999983
6.85user 0.04system 0:06.55elapsed 105%CPU (0avgtext+0avgdata 170388maxresident)k
0inputs+0outputs (0major+234minor)pagefaults 0swaps

$ /usr/bin/time build/debug/eratosthenes
Finding all prime numbers < 1000000
Found 78498 primes < 1000000
First and last values are:
2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37 ... 999809, 999853, 999863, 999883, 999907, 999917, 999931, 999953, 999959, 999961, 999979, 999983
32.87user 1.51system 0:32.18elapsed 106%CPU (0avgtext+0avgdata 7535844maxresident)k
728inputs+0outputs (3major+674134minor)pagefaults 0swaps
```

One of the reasons for this different profile in resources usage is that the debug version of `bits` classes use debugging contracts with descriptive messages, particularly in `BitMap` classes. These messages create `String` objects that are allocated but never used.

For instance, in `BitMap._get_item`:

```pony
Assert(offset < _bits.size(),
      "[BitMap._get_item] Can't access element at index " + offset.string() +
      " (size=" + _bits.size().string() + ")", true)?
```

Pony evaluates function arguments eagerly — before the call. So `offset.string()`, `_bits.size().string()`, and all the string concatenations execute on every single call to `_get_item`, `_set_item`, `_get`, `_set`, and `_ensure`, even when the assertion passes (which is virtually always).

The sieve does O(n log log n) ≈ ~3.5 million unset calls for n=1,000,000. Each unset calls `_ensure` + `_get` + `_set`, each of which builds a multi-piece string error message. That's tens of millions of heap allocations for strings that are immediately discarded — filling the pool allocator's free lists with 128 MiB blocks never returned to the OS.

In release mode, these assertions with their useless messages are eliminated.
