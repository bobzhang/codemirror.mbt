///|
test "embedded streams use the raw word start and preserve past-end positions" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sparql"))
  let st = (m.start_state)(0)
  for
    (line, start, pos, end, style) in [
      ("SELECT", 0, -1, 6, "keyword"),
      ("SELECT", 1, -1, 6, "variable"),
      ("xCOUNT", 1, 3, 6, "builtin"),
      ("xASK", 1, 6, 6, "keyword"),
      ("😀SELECT", 0, 0, 1, "variable"),
      ("?𠮷", 0, 0, 1, "variable-2"),
      ("'open", 0, 0, 5, "string"),
      ("x", 0, 8, 8, "string"),
      ("'", 0, -3, 1, "string"),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), Some(style))
    assert_eq(s.pos, end)
  }
}

///|
test "a failed QName lookahead is specific to its physical line and offsets" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sparql"))
  let st = (m.start_state)(0)
  for
    (line, pos, end, style) in [
      ("q:r x.x.x", 4, 5, "variable"),
      ("q:r x.x.x", 0, 3, "atom"),
      ("----x:z", 4, 7, "atom"),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = pos
    s.pos = pos
    assert_eq(st.token(s), Some(style))
    assert_eq(s.pos, end)
  }
}
