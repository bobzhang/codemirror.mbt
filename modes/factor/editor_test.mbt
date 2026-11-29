///|
test "copied Factor state retains independent pending capture lengths" {
  let state = @mode.start_state(
    @mode.get_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("text/x-factor"),
    ),
  )
  let stream = @mode.StringStream::new("M: Test name")
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 2)
  let copy = state.copy()
  let detached = @mode.StringStream::new("x")
  assert_eq(copy.token(detached), None)
  assert_eq(detached.pos, 1)
  detached.pos = 0
  assert_eq(copy.token(detached), Some("def"))
  assert_eq(detached.pos, 4)
  assert_eq(state.token(stream), None)
  assert_eq(stream.pos, 3)
  assert_eq(state.token(stream), Some("def"))
  assert_eq(stream.pos, 7)
}

///|
test "a shortened or replaced editor word invalidates its old quote bound" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("factor"),
  )
  for
    (before, after, expected_end) in [
      ("USING:;USING:bc ", "USING:;USING:b\" ", 15),
      ("USING:;USING:b ", "USING:;USING:b\"", 15),
      ("USING:;USING:bcde ", "USING:;x\"", 9),
    ] {
    let s = @mode.start_state(mode)
    let stream = @mode.StringStream::new(before)
    assert_eq(s.token(stream), Some("keyword"))
    assert_eq(s.token(stream), Some("keyword"))
    assert_eq(stream.pos, 7)
    stream.string = after
    assert_eq(s.token(stream), Some("string"))
    assert_eq(stream.pos, expected_end)
  }
}

///|
test "empty detached streams keep their raw cursor in each string phase" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("factor"),
  )
  for opener in ["\"", "\"\"\"", "STRING: "] {
    let s = @mode.start_state(mode)
    let enter = @mode.StringStream::new(opener)
    while !enter.eol() {
      ignore(s.token(enter))
    }
    let empty = @mode.StringStream::new("")
    empty.pos = -1
    assert_eq(s.token(empty), Some("string"))
    assert_eq(empty.pos, -1)
  }
}
