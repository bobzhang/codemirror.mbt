///|
test "qualified dialect constructors match across both package paths" {
  let dialects : Array[@mscgen.Dialect] = [
    @mscgen.Dialect::Mscgen,
    @mscgen.Dialect::Xu,
    @mscgen.Dialect::Msgenny,
  ]
  for i, legacy in dialects {
    let portable : @shared.Dialect = legacy
    let tag = match portable {
      @mscgen.Dialect::Mscgen => 0
      @mscgen.Dialect::Xu => 1
      @mscgen.Dialect::Msgenny => 2
    }
    assert_eq(tag, i)
  }
}
