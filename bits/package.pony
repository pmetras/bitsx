"""
# BitSet Bitmap for Pony

This implementation of a BitSet/BitMap uses a dynamic data structure inspired
from [Roaring Bitmaps](https://github.com/RoaringBitmap). For very large bit sets,
like when using databases indices, it can use efficient compressed structures
to optimize both storage and performance.

If the bit set is relatively small and its content is dense, using a `_BitRange`
can be a better alternative.

## References

- [Roaring bitmap README](https://github.com/RoaringBitmap/RoaringBitmap)
- [Publications on roaring bitmaps](https://roaringbitmap.org/publications/)

## Content of package

* `_BitRange`: a flexible bitmap
* `BitMaskDecoder`: (System) utility functions to deal with bit patterns in
  unsigned integers.
* `ArrayBitMaskDecoder`: (System) utility functions to deal with bit patterns
  in arrays of unsigned integers.

"""
