///|
test "the xml state and spans are shared across both import paths" {
  let state : @shared.State = @xml.State::new()
  let old : @xml.State = state
  assert_eq(old.tokenize_line("<tag/>"), @shared.tokenize("<tag/>")[0])
}
