# Pony bits

The Pony `BitSet` is a data structure to manipulate sets of bits. It is similar
to [BitSet Bitmap](https://github.com/BitSetBitmap/BitSetBitmap) in that
it optimizes both space and performances. It can be used in any situation when
you need to store and work with a large number of bits.

`BitRange` is a simpler data structure used by `BitSet` that is optimized for
dense bitsets where the number of `true` vs `false` bits are balanced. A dense
bitset can be used to create a sieve of values like in the
[Sieve of Eratosthenes](https://en.wikipedia.org/wiki/Sieve_of_Eratosthenes)
used for finding prime numbers (see eratosthenes examples).

## Main features

- The memory requirements of the `BitSet` adapts dynamically to its content.
- `BitSet`s can be created and constructed bit by bit, or converted from a
  binary string representation.
- Create new `BitSet` from `clone` or `get_range`.
- Individual bit operations: `set`, `unset`, `flip`.
- Range of bits operations: `set_range`, `unset_range`, `flip_range`.
- In place range of bits operations: `set_range_in_place`, `unset_range_in_place`, `flip_range_inplace`.
- Set operations with `in_place` variants: `not`, `or`, `and`, `xor`, `contains`.
- Count the number of bits in the set with `cardinality`.
- Iterator on bits `true` or `false`, in increasing or decreasing index order.
- Dump as string representation of hexadecimal `U64` array.
- Support for [Roaring Serialization Format](https://github.com/RoaringBitmap/RoaringFormatSpec)

## Code sample

```pony
actor Main
  new create(env: Env) =>
    let b = BitSet(12)
    env.out.print(b.is_empty().string())
    b.set(0)
    b.set(7)
    b.set(15)
    b.set(63)
    b.set(64)
    b.set(127)
    env.out.print("b string = " + b.string())
    env.out.print("b hex = " + b.hex_dump())
    let u = b.clone()
    u.set(1)
    u.set(6)
    u.set(128)
    env.out.print("u string = " + u.string())
    let v = u and b
    env.out.print("v string = " + v.string())
    env.out.print("max(v) = " + v.max().string())
    env.out.print("cardinality(v) = " + v.cardinality().string())
    let w = not u
    env.out.print("not u = " + (not u).string())
    env.out.print("u contains v = " + u.contains(v).string())
    env.out.print("b contains u = " + b.contains(u).string())
    for i in (not u).keys(false, false) do
      env.out.print("Bit of not u " + i.string() + " is unset")
    end
    for i in b.keys() do
      env.out.print("Bit of b " + i.string() + " is set")
    end
    for i in (not b).keys(where tb = false) do
      env.out.print("Bit of not b " + i.string() + " is unset")
    end
    let c = BitSet()
    c.set(0)
    c.set(2)
    c.set(4)
    c.set(8)
    env.out.print("c string = " + c.string())
    c.flip_range(2, 15)
    env.out.print("d string = " + c.string())
    let d = BitSet()
    d.set_range_in_place(10, 20)
    env.out.print("d = " + d.string())
```

## Tests

Numerous tests validate each methods.

## TODO and future improvements

[X] Add conversion functions `u64()`, `u32()`, ... `i8()`.
[ ] Add `width` parameter to formated_string.
[ ] Check capabilities of functions that return `BitSet`s or `BitRange`s. For
    instance, what capability should `fun clone(): BitSet` return?
[X] Rename `Bitset` to `BitRange` to be a left-bounded (low bit bound) range of
    bits. Each `BitRange` is defined as `[low; high)`. Then we can define a
    `Bitset` as a union of `BitRange`s. See if the public API can remain stable.
[X] Add `base` parameter in constructor to shift the `BitRange` by `base` bits.
[X] Add option to prevent automatic resizing.
[ ] Change `BitMap._ensure(needed_capacity)` to `BitMap._ensure(index)` to check
    `BitMap` invariant in a central place. Or let `_ensure` for array size and
    create a broader invariant.
[ ] Replace descending `Range` by `Reverse`, better fit for `USize`? Impact with
    new `Range` RFC?
[X] Support sliced arrays. Presently, the `_bits` array is indexed from 0 to the
    highest bit in the set with index N. If there is only one bit in that set, we
    allocate N/8 bytes of memory to store that set. If instead we keep the lower
    and higher bounds of the set, we could reduce the size of the underlying array.
[X] Include bitset representation for better support of sparse sets.
[ ] Replace `delta` by corresponding `that._shift - _shift` and clean the code from
    extra tests.
