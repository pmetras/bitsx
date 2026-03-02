"""
# Assert package

Update: 2021-12-30: P. Métras - Ability for `Assert` to stop execution when
condition is violated.

Contains runtime assertions. If you are looking for assertion that only run
when your code was compiled with the `debug` flag, check out `Assert`. For
assertions that are always enabled, check out `Fact`.
"""

use @pony_os_stderr[Pointer[U8]]()
use @fprintf[I32](stream: Pointer[U8] tag, fmt: Pointer[U8] tag, ...)
use @exit[None](status: I32)

primitive Assert
  """
  This is a debug only assertion. If the test is false, it will print any
  supplied error message to stderr and raise an error. If `abort` is
  true, then program execution will stop in debug mode, printing
  location where the condition was violated.

  Note that the `Assert` is a void operation in release mode, but evaluation
  of its parameters is not. Particularly, if you build a `msg` string from the
  context of the call, this operation will always occur, even in release mode.
  To prevent this, that can create new `String` and other objects, you should
  guard the `Assert(...)` calls into an `ifdef debug then ... Assert(...) ... end` block.
  """
  fun apply(test: Bool, msg: String = "", abort: Bool = false, loc: SourceLoc = __loc) ? =>
    ifdef debug then
      try
        Fact(test, msg)?
      else
        if abort then
          @fprintf(@pony_os_stderr(),
            "ABORT: Unreachable condition at %s:%zu (in %s method)\n".cstring(),
            loc.file().cstring(),
            loc.line(),
            loc.method_name().cstring())
          @exit(1)
        end
        error
      end
    end


primitive Fact
  """
  This is an assertion that is always enabled. If the test is false, it will
  print any supplied error message to stderr and raise an error.
  """
  fun apply(test: Bool, msg: String = "") ? =>
    if not test then
      if msg.size() > 0 then
        @fprintf(@pony_os_stderr(), "%s\n".cstring(), msg.cstring())
      end
      error
    end
