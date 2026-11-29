///|
test "raw editor callbacks return the closing comment boundary before consuming it" {
  let mode = @clojure.clojure_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("clojure"),
  )
  let state = @mode.start_state(mode)
  let open = @mode.StringStream::new("(comment z")
  assert_eq(state.token(open), Some("bracket"))
  open.start = open.pos
  assert_eq(state.token(open), Some("comment"))
  let copy = state.copy()
  let close = @mode.StringStream::new(")")
  assert_eq(copy.token(close), Some("comment"))
  assert_eq(close.pos, 0)
  assert_eq(copy.token(close), Some("bracket"))
  assert_eq(close.pos, 1)
  let still = @mode.StringStream::new("more")
  assert_eq(state.token(still), Some("comment"))
}
