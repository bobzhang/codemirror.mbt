///|
test "signed cursors distinguish regexp suffixes, literal slices and next" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-mscgen"),
  )
  let st = (m.start_state)(0)
  for
    (line, pos, end, style) in [
      ("box", -8, -5, "keyword"),
      ("xnote", -4, 0, "keyword"),
      ("x[", -1, 0, "base"),
      ("[x", -2, -1, "bracket"),
      ("aID", -2, 0, "attribute"),
      ("x]x", -2, -1, "bracket"),
      ("😀msc", 1, 2, "base"),
      ("msc", 4, 4, "base"),
      ("/*x", 0, 3, "comment"),
      ("x", 9, 1, "comment"),
      ("*/", 0, 2, "comment"),
      ("\"", 0, 1, "string"),
      ("x", 9, 1, "string"),
    ] {
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = -3
    assert_eq(st.token(s), Some(style))
    assert_eq(s.pos, end)
  }
}
