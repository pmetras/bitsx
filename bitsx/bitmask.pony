
use "../assertx"
use "buffered"

type BitMaskRange is (USize, USize)
    """
    Defines the range `[low, high)` of bits of the mask that are set to `true`.
    
    Note that `low` and `values` must be in the open interval `[0, A(0).bitwidth())`
    when using a `BitMaskDecoder[A]` else behaviour is undefined.

    Example:
    Considering a 16-bits **word** value `0b_00001010_00111100`, we can define
    the bit-mask `0b_00000011_11110000` that can be declared as
    `BitMaskRange(4, 10)`.
    """


primitive BitMaskDecoder[A: (Unsigned & UnsignedInteger[A])]
  """
  A collection of functions to deal with bit patterns in word `A`.

  TODO: Add the ability to deal with bits order (Big-indian or Little-indian first).
  See [`Platform.littleendian`](https://stdlib.ponylang.io/builtin-Platform/#littleendian)
  and [`Platform.bigendian`](https://stdlib.ponylang.io/builtin-Platform/#bigendian).
  """

  fun apply(x: A, m: BitMaskRange): A =>
    """
    Return the value of `x` corresponding to the mask `m`.
    """
    try _check_mask(m)? end
    let low: A = A.from[USize](m._1)
    let high: A = A.from[USize](m._2)
    (x >> low) and ((A.from[USize](1) << (high - low)) - A.from[USize](1))


  fun update(x: A, m: BitMaskRange, value: A): A =>
    """
    Change the bits of `x` in the mask position `m` to `value`. Returns the new `A`
    value. If `value` can't fit in the bit mask, it is truncated and an error
    message is printed in debug mode.
    """
    try _check_mask(m)? end
    let low: A = A.from[USize](m._1)
    let high: A = A.from[USize](m._2)
    x or ((A.max_value() << low) and ((A.from[USize](1) << high) - A.from[USize](1)) and (value << low))


  fun _check_mask(m: BitMaskRange, value: A = A.min_value()) ? =>
    """
    In debug mode, check that the mask tuple is valid:

    * `m.low < m.high`
    * `m.high < A.bitwidth`
    * If `value != 0`, then `value` can fit in (m.high - m.low) bits without
    truncation.

    Print error message in case of error.

    The assertions are into an `ifdef debug` block to prevent string evaluations
    when in release mode.
    """
    ifdef debug then
      Assert(m._1 < m._2,
            "[BitMaskDecoder._check_mask] Lower bound (" + m._1.string() +
            ") of BitMaskRange must be inferior to higher bound (" +
            m._2.string() + ")")?
      Assert(m._2 <= USize.from[A](A.min_value().bitwidth()),
            "[BitMaskDecoder._check_mask] Higher bound (" +
            m._2.string() + ") of BitMaskRange must be less than type width (" +
            A.min_value().bitwidth().string() + ")")?
      Assert((((A.from[USize](1) <<A.from[USize](m._2 - m._1)) - A.from[USize](1)) and value) == value,
            "[BitMaskDecoder._check_mask] The value (" + value.string() +
            ") is too large to fit in " + (m._2 - m._1).string() + " bits")?
    end
    

primitive ArrayBitMaskDecoder[A: (Unsigned & UnsignedInteger[A])]
  """
  Using a `BitMaskDecoder` in an array of `A`.
  """

  fun apply(x: Array[A] box, i: USize, m: BitMaskRange): A ? =>
    """
    Return the value of element `x(i)` corresponding to the mask `m`.
    """
    BitMaskDecoder[A](x(i)?, m)


  fun update(x: Array[A]ref , i: USize, m: BitMaskRange, value: A): A ? =>
    """
    Change the bits of `x(i)` in the mask position `m` to `value`. Returns the
    new `A` value. If `value` can't fit in the bit mask, it is truncated and a
    error message is printed in debug mode.
    """
    x(i)? = BitMaskDecoder[A].update(x(i)?, m, value)
