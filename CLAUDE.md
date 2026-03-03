# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A Pony language library implementing efficient bitset/bitmap data structures (`bits` package). Provides adaptive storage that switches between sparse and dense representations based on content.

## Build Commands

The project uses `ponyc` (Pony compiler) via Make. The compiler path is configured in the Makefile as `~/.local/share/ponyc/bin/ponyc`.

```bash
make unit-tests          # Build and run unit tests (--exclude=integration --sequential)
make test                # Run unit tests + build examples
make build-examples      # Build all example programs
make docs                # Generate API documentation
make clean               # Remove build directory
make config=release test # Release build (no --debug flag)
```

Tests compile from the `bits/` directory and produce `build/debug/bits`. Run the binary directly to pass different test flags:
```bash
build/debug/bits --exclude=integration --sequential
```

## Architecture

Roaring64-compatible bitmap: 48/16 bit addressing split (USize base key + U16 intra-container offset), with three adaptive container types and an ART top-level index.

**BitSet** (`bitset.pony`) is the main public API — a container managing a collection of interval-based sub-containers, each covering a 2^16 bit range. Containers are stored in an Adaptive Radix Tree (ART) for O(k) lookup. It adapts storage per interval:

- **_BitArray** (`_bitarray.pony`): Sparse storage — sorted U16 array of set-bit indices, used when fewer than 4,096 bits are set in an interval. Uses binary search for lookups. Each container supports container-level set algebra (`op_or`, `op_and`, `op_xor`, `op_and_not`).
- **_BitRange** (`_bitrange.pony`): Dense storage — wraps BitMap (1,024 U64 words = 8 KB) for intervals with many set bits. Covers fixed `[2^16 * base, 2^16 * (base+1))` ranges. Bulk operations delegate to `BitMap`'s word-level methods.
- **_BitRLE** (`_bitrle.pony`): Run-length encoded storage — sorted array of `(U16, U16)` pairs representing contiguous runs `[start, start+length)`. Used when runs ≤ 2,047 and data has long consecutive sequences.

Conversion thresholds (matching Roaring spec):
- _BitArray ↔ _BitRange: 4,096 elements (8 KB crossover)
- _BitArray ↔ _BitRLE: when runs < cardinality/2 (RLE saves space)
- _BitRange ↔ _BitRLE: when runs ≤ 2,047 (RLE: runs×4 bytes < bitmap: 8,192 bytes)

Set algebra uses a two-pointer merge over sorted container arrays with container-level bulk operations.

**BitMap** (`bitmap.pony`) is the low-level dense bitmap backed by a dynamically-sized U64 array. Supports bit/range operations, set algebra (or/and/xor/not), cardinality, iteration, and hex formatting.

**_Bits** (`_bits.pony`): Constants and helpers for interval boundary calculations and restructuring decisions (when to convert between container types).

**BitMaskDecoder** (`bitmask.pony`): Bit extraction primitives for U64 values and arrays.

The `stdlib/` directory contains supplementary modules:
- **ArtTree** (`stdlib/algorithms/art.pony`): Generic Adaptive Radix Tree with USize keys, O(k) lookup/insert/delete, path compression, and adaptive node sizing (4→16→48→256 children).
- **BinarySearch** (`stdlib/algorithms/binary_search.pony`): Binary search utilities.
- **Assert** (`stdlib/assert/`): Assertion helpers.
- **GCD** (`stdlib/algorithms/`): Greatest common divisor.

## Style

Follows the extended [Pony standard library Style Guide](./STYLE_GUIDE.md).

## Behavior rules

Apply rules from [AGENTS.md](./AGENTS.md).