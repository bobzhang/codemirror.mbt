///|
test "embedded streams use their raw token start and one-unit cursor" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ttcn-asn"),
  )
  for
    (line, start, pos, end, style) in [
      ("INTEGER", 0, 2, 7, "builtin storage"),
      ("INTEGER", 1, 2, 7, "variable"),
      ("😀abc", 0, 0, 1, "variable"),
      ("BEGIN", 0, -1, 5, "keyword"),
      ("GET", 0, 4, 4, "variable cmipVerbs"),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.start = start
    stream.pos = pos
    let st = (m.start_state)(0)
    assert_eq(st.token(stream), Some(style))
    assert_eq(stream.pos, end)
  }
}
