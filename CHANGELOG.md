# Change Log

All notable changes to this project will be documented in this file. This project adheres to [Semantic Versioning](http://semver.org/) and [Keep a CHANGELOG](http://keepachangelog.com/).

## [1.0.0] - unreleased

### Added
- Complete `bitsx` package implementing Roaring64-compatible bitmaps for the Pony language.
- `BitSet`: Primary API for adaptive bit sets, automatically choosing between sparse, dense, and RLE storage.
- Adaptive Storage Containers:
    - `_BitArray`: Sparse storage using sorted `U16` indices for low-density intervals.
    - `_BitRange`: Dense storage using 8KB bitmaps for high-density intervals.
    - `_BitRLE`: Run-Length Encoded storage for efficient handling of long bit runs.
- Set Algebra Operations: High-performance `union`, `intersect`, `difference`, and `remove` (subtraction) using container-level bulk operations.
- Serialization: `RoaringSerializer` with support for both 32-bit and 64-bit Roaring Bitmap formats.
- Instrumentation: `BitSetLog` for CSV-based lifecycle tracking of container transitions and operations.
- Boundary Discovery: Efficient `min()` and `max()` operations for O(log N) retrieval of range boundaries.
- Bit Manipulation: `BitMaskDecoder` and `ArrayBitMaskDecoder` for typed bitmask extraction and updates.
- Iteration: Lazy `keys()` iterator supporting both forward and backward traversal.
- Range Operations: Optimized `set_range`, `unset_range`, and `flip_range` with container-aware bulk updates and non-partial `BitMap.get_range()`.
- Examples: 
    - `eratosthenes`: Sieve of Eratosthenes comparison between `BitSet`, `BitMap`, and standard arrays.
    - `tcp_packet`: Demonstration of bitmask utilities for protocol header manipulation.
- Performance Optimizations:
    - O(k) container lookup via Adaptive Radix Tree (ART).
    - Allocation-free container co-iteration for `le`, `ge`, `eq`, and `intersects` predicates.
    - Optimized `cardinality()` that avoids container cloning.
