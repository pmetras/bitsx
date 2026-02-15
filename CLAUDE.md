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

**BitSet** (`bitset.pony`) is the main public API — a container managing a collection of interval-based sub-containers, each covering a 2^16 bit range. It adapts storage per interval:

- **_BitArray** (`_bitarray.pony`): Sparse storage — sorted U16 array of set-bit indices, used when fewer than 2^12 bits are set in an interval. Uses binary search for lookups.
- **_BitRange** (`_bitrange.pony`): Dense storage — wraps BitMap for intervals with many set bits. Covers fixed `[2^16 * base, 2^16 * (base+1))` ranges.

**BitMap** (`bitmap.pony`) is the low-level dense bitmap backed by a dynamically-sized U64 array. Supports bit/range operations, set algebra (or/and/xor/not), cardinality, iteration, and hex formatting.

**_Bits** (`_bits.pony`): Constants and helpers for interval boundary calculations and restructuring decisions (when to convert between sparse/dense).

**BitMaskDecoder** (`bitmask.pony`): Bit extraction primitives for U64 values and arrays.

The `stdlib/` directory contains supplementary modules (binary search, assertions, GCD) used internally.

## Style

Follows the [Pony standard library Style Guide](https://github.com/ponylang/ponyc/blob/main/STYLE_GUIDE.md).
