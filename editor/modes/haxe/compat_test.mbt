///|
test "the editor package uses the standalone haxe state" {
  let state : @shared.State = @haxe.State::new()
  let old : @haxe.State = state
  assert_eq(old.tokenize_line("class"), @shared.tokenize("class")[0])
  let hxml : @shared.HxmlState = @haxe.HxmlState::new()
  assert_eq(hxml.tokenize_line("--debug"), @haxe.tokenize_hxml("--debug")[0])
}
