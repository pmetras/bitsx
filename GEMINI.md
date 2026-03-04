# bitsx

Efficient BitSet data structure with bits manipulation tools, implementing a Roaring64-compatible bitmap for the Pony language.

## Project Overview

`bitsx` is a performance-oriented library that provides adaptive storage for large bit sets. It automatically switches between sparse and dense representations (containers) based on the density of the set bits within 2^16-bit intervals.

### Key Features
- **Adaptive Storage**: Automatically chooses between `_BitArray` (sparse), `_BitRange` (dense), and `_BitRLE` (run-length encoded).
- **Efficient Set Algebra**: Union, intersection, difference, and symmetric difference operations are implemented using container-level bulk operations (up to 64x faster than bit-by-bit).
- **O(k) Lookup**: Uses an Adaptive Radix Tree (ART) to index containers, providing fast access independent of the total number of bits.
- **Roaring64 Compatible**: Follows the addressing split and threshold conventions of Roaring bitmaps.

## Architecture

- **BitSet**: The primary public API. Manages a collection of containers via an ART.
- **Containers** (`_Container` type):
    - `_BitArray`: Sorted `U16` array of indices (sparse, < 4,096 bits).
    - `_BitRange`: Dense `BitMap` (8 KB, >= 4,096 bits).
    - `_BitRLE`: Sorted array of `(start, length)` pairs (efficient for long runs).
- **BitMap**: Low-level dense bitmap backed by a `U64` array.
- **Adaptive Radix Tree (ART)**: Located in `../collectionsx/art_tree.pony`, used for indexing containers.
- **Serialization & Tooling**:
    - `Roaring64Serializer` / `Roaring32Serializer`: Implements the Roaring bitmap serialization format for 32-bit and 64-bit sets.
    - `BitSetLog`: Provides CSV-based instrumentation for tracking container transitions and operations.
    - `BitMask`: Utilities for fast bitmask generation and manipulation.
    - `Endian`: Cross-platform byte order utilities for serialization.

## Build and Test

The project uses `make` for building and testing.

```bash
make test                # Run all unit tests and build examples
make unit-tests          # Run only unit tests
make build-examples      # Build example programs (eratosthenes, tcp_packet)
make docs                # Generate API documentation in build/bitsx-docs
make clean               # Remove build artifacts
```

## Development Conventions

- **Style**: Follows the extended [Pony standard library Style Guide](./STYLE_GUIDE.md).
- **Optimization Strategy**: Set operations and predicates (`le`, `ge`, `eq`, `intersects`) should be implemented using co-iteration over containers whenever possible to avoid bit-by-bit processing.
- **Testing**: Unit tests are located in the `tests/` directory. New features or optimizations must be verified with corresponding test cases.

## Recent Optimizations

- **Subset/Superset Operations**: `BitSet.le` and `BitSet.ge` have been optimized to use a two-pointer merge on containers and container-level `is_subset` checks, significantly improving performance for large bitsets.
- **Equality and Intersection**: `BitSet.eq` and `BitSet.intersects` now use efficient container-level co-iteration.
- **Fast Boundary Discovery**: Added `min()` and `max()` to `BitSet` for O(log N) retrieval of the lowest and highest set bits.
- **Read-Only Performance**: Optimized `cardinality()` and implemented allocation-free co-iteration for `eq()`, `le()`, and `intersects()` to avoid unnecessary container cloning and array allocations during set comparisons.

## Behavior rules

Apply rules from [AGENTS.md](./AGENTS.md).