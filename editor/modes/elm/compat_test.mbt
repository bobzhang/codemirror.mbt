///|
test "both Elm package paths continue the same lexical state" {
  let state : @elm.State = @shared.State::new()
  ignore(state.tokenize_line("{- open"))
  let portable : @shared.State = state
  assert_eq(portable.tokenize_line("still -}")[0].style, Some("comment"))
}
