///|
test "editor retains independent token starts, signed cursor and guarded EOF" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("livescript"),
  )
  for
    (line, start, pos, end, k) in [
      ("xwhile", 1, 3, 3, ""),
      ("xif", -2, -2, 0, "keyword"),
      ("😀e", 1, 1, 3, "variable"),
      ("x", 9, 9, 9, "error"),
      ("", 0, 0, 0, "error"),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), Some(k))
    assert_eq(s.pos, end)
  }
}

///|
test "class lookahead follows changed editor input and expires at EOF" {
  let st : &@mode.ModeState = Editor::{
    lex: State::new(),
    indent: 0,
    content: "",
  }
  let old = "/[ /[ " + "a".repeat(64)
  let s = @mode.StringStream::new(old)
  assert_eq(st.token(s), Some("keyword operator"))
  s.start = s.pos
  ignore(st.token(s))
  s.start = s.pos
  assert_eq(s.pos, 3)
  s.string = old[:old.length() - 2].to_owned() + "]/"
  assert_eq(st.token(s), Some("string regex"))
  assert_eq(s.pos, old.length())
  assert_true(classes_for(s).range is None)
  // A replaced token containing many classes compares its input once.
  let common = "/[ /" + "[a]".repeat(4096)
  let changed = @mode.StringStream::new(common + "[")
  assert_eq(st.token(changed), Some("keyword operator"))
  changed.pos = 3
  changed.start = 3
  changed.string = common + "/"
  assert_eq(st.token(changed), Some("string regex"))
  assert_eq(changed.pos, common.length() + 1)
  assert_true(classes_for(changed).range is None)
}
