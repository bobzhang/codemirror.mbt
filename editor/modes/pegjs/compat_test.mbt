///|
test "both PEG module paths share the grammar and JavaScript parser" {
  let state : @shared.State = @pegjs.State::new()
  let legacy : @pegjs.State = state
  assert_eq(
    legacy.tokenize_line("rule = { return 1 }"),
    @shared.tokenize("rule = { return 1 }")[0],
  )
}
