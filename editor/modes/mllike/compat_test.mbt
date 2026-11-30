///|
test "qualified dialect constructors match across both package paths" {
  let dialects : Array[@mllike.Dialect] = [
    @mllike.Dialect::ML,
    @mllike.Dialect::OCaml,
    @mllike.Dialect::FSharp,
    @mllike.Dialect::SML,
  ]
  for i, legacy in dialects {
    let portable : @shared.Dialect = legacy
    let tag = match portable {
      @mllike.Dialect::ML => 0
      @mllike.Dialect::OCaml => 1
      @mllike.Dialect::FSharp => 2
      @mllike.Dialect::SML => 3
    }
    assert_eq(tag, i)
  }
}
