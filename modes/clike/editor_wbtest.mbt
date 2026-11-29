///|
test "raw editor offsets retain split, signed and past-end word tests" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-csrc"),
  )
  for
    (line, pos, start, end, style) in [
      ("xxint", 2, 2, 5, "type"),
      ("xxint", 2, 1, 5, "variable"),
      ("😀int", 1, 1, 5, "variable"),
      ("😀int", 2, 2, 5, "type"),
      ("xx09", -2, 0, -1, "variable"),
      ("int", 9, 0, 9, "type"),
    ] {
    let state = (m.start_state)(0)
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.start = start
    assert_eq(state.token(stream), Some(style))
    assert_eq(stream.pos, end)
  }
}

///|
test "Ceylon radix prefixes advance runMode and retain valid literal boundaries" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ceylon"),
  )
  for
    (line, length) in [
      ("#include <zmq.h>", 1),
      ("#", 1),
      ("#z", 1),
      ("$", 1),
      ("$z", 1),
      ("#FF", 3),
      ("$101", 4),
      ("$_01", 4),
    ] {
    let s = @mode.StringStream::new(line)
    let st = (mode.start_state)(0)
    assert_eq(st.token(s), Some("number"))
    assert_eq(s.pos, length)
    while !s.eol() {
      s.start = s.pos
      ignore(st.token(s))
      assert_true(s.pos > s.start)
    }
  }
}

///|
test "PHP interpolation hands off without consuming its opener" {
  let php = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-php"),
  )
  let st = (php.start_state)(0)
  let s = @mode.StringStream::new("\"{$v}\"")
  assert_eq(st.token(s), Some("string"))
  s.start = s.pos
  let fork = st.copy()
  assert_eq(st.token(s), Some("string"))
  assert_eq(s.pos, 1)
  assert_eq(st.token(s), None)
  assert_eq(s.pos, 2)
  let other = @mode.StringStream::new("plain\"")
  assert_eq(fork.token(other), Some("string"))
  assert_eq(other.pos, 6)
}

///|
test "a PHP heredoc retains raw UTF-16 delimiter boundaries from stream.start" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-php"),
  )
  let state = (mode.start_state)(0)
  let opener = @mode.StringStream::new("aa😀<<<TAG")
  opener.start = 0
  opener.pos = 4
  assert_eq(state.token(opener), Some("string"))
  assert_eq(opener.pos, 10)
  let near = @mode.StringStream::new("<<<TAG")
  assert_eq(state.token(near), Some("string"))
  assert_true(!(state.get("tokenize") is Null))
  let exact = @mode.StringStream::new("😀<<<TAG")
  exact.start = 1
  exact.pos = 1
  assert_eq(state.token(exact), Some("string"))
  assert_true(state.get("tokenize") is Null)
}
