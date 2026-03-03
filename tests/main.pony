use "pony_test"

use "../bits"

actor Main is TestList
  new create(env: Env) =>
    PonyTest(env, this)

  new make() => None

  fun tag tests(test: PonyTest) =>
    BitMapTests.tests(test)
    PrivateBitSetTests.tests(test)
    PrivateBitRLETests.tests(test)
    ArtTreeTests.tests(test)
    ReproduceBugTests.tests(test)
    RoaringTests.tests(test)
    RoaringDataTests.tests(test)
