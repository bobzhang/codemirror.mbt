///|
test "raw positions, independently supplied token starts and copied string state" {
  let mode = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("vb"))
  for
    (line, pos, start, end, expected) in [
      ("xxx12", -2, -2, 0, Some("number")),
      ("x.Next", 2, 1, 6, Some("keyword")),
      ("x", 4, 1, 4, Some("error")),
      ("😀", 1, 1, 2, Some("error")),
    ] {
    let state = (mode.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq(state.token(s), expected)
    assert_eq(s.pos, end)
  }
  let st = State::new(single_line_string_errors=true)
  let open = @mode.StringStream::new("\"open")
  assert_eq((st as &@mode.ModeState).token(open), Some("error"))
  let fork = (st as &@mode.ModeState).copy()
  let close = @mode.StringStream::new("a\"")
  close.pos = -2
  assert_eq(fork.token(close), Some("string"))
  assert_eq(close.pos, 2)
  assert_eq(
    (st as &@mode.ModeState).token(@mode.StringStream::new("still open")),
    Some("error"),
  )
}
