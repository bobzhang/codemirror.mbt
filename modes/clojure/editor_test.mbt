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

///|
test "raw Clojure continuation readers stop on the empty unit before offset zero" {
  let m = @clojure.clojure_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("clojure"),
  )
  let string = @mode.start_state(m)
  ignore(string.token(@mode.StringStream::new("\"open")))
  let line = @mode.StringStream::new("a\"z")
  line.start = -1
  line.pos = -1
  assert_eq(string.token(line), Some("string"))
  assert_eq(line.pos, 0)
  assert_eq(string.token(line), Some("string"))
  assert_eq(line.pos, 2)
  let comment = @mode.start_state(m)
  let open = @mode.StringStream::new("(comment z")
  ignore(comment.token(open))
  open.start = open.pos
  ignore(comment.token(open))
  let close = @mode.StringStream::new("x)y")
  close.start = -1
  close.pos = -1
  assert_eq(comment.token(close), Some("comment"))
  assert_eq(close.pos, 0)
  assert_eq(comment.token(close), Some("comment"))
  assert_eq(close.pos, 1)
  assert_eq(comment.token(close), Some("bracket"))
  assert_eq(close.pos, 2)
}

///|
test "a parent cursor beyond the line remains beyond it" {
  let m = @clojure.clojure_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("clojure"),
  )
  let s = @mode.start_state(m)
  let line = @mode.StringStream::new("x")
  line.start = 2
  line.pos = 2
  assert_eq(s.token(line), Some("error"))
  assert_eq(line.pos, 2)
}
