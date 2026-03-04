"""
# BitSet Bitmap for Pony

A Roaring64-compatible bitmap implementation for Pony. Uses a 48/16 bit
addressing split: USize keys select a container (top bits), and U16 offsets
address bits within each 2^16-bit container. This allows efficient storage
of arbitrarily large bit sets with adaptive per-interval representation.

## Container Types

Each 2^16-bit interval uses one of three container types, chosen automatically
based on the data density:

* **_BitArray** (sparse): sorted U16 array of set-bit indices. Used when fewer
  than 4,096 bits are set. Compact for sparse data (2 bytes per bit).
* **_BitRange** (dense): wraps a `BitMap` of 1,024 U64 words (8 KB). Used when
  4,096 or more bits are set. Efficient bulk operations via word-level logic.
* **_BitRLE** (run-length encoded): sorted array of `(start, length)` U16 pairs
  representing contiguous runs. Used when the number of runs is ≤ 2,047
  (saves space over bitmap) and the data has long consecutive sequences.

Containers are stored in an [Adaptive Radix Tree (ART)](https://en.wikipedia.org/wiki/Radix_tree)
keyed by interval base, providing O(k) lookup independent of the number of containers.

## Set Algebra

All set operations (union, intersection, difference, symmetric difference) use
a two-pointer merge over the sorted container keys with container-level bulk
operations — up to 64x faster than bit-by-bit iteration.

## References

- [Roaring bitmap README](https://github.com/RoaringBitmap/RoaringBitmap)
- [Publications on roaring bitmaps](https://roaringbitmap.org/publications/)
- [The Adaptive Radix Tree (Leis et al., ICDE 2013)](https://db.in.tum.de/~leis/papers/ART.pdf)

## Content of package

* `BitSet`: the main public API for large adaptive bit sets.
* `BitMap`: low-level dense bitmap backed by a dynamically-sized U64 array.
* `BitMaskDecoder`: utility functions to deal with bit patterns in
  unsigned integers.
* `ArrayBitMaskDecoder`: utility functions to deal with bit patterns
  in arrays of unsigned integers.
* `BitSetLog`: utility class to log instrumented `BitSet` objects.
"""
