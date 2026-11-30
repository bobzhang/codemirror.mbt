///|
test "embedded DTD preserves clipped tokens, rewound suffix searches and EOL" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("application/xml-dtd"),
  )
  let state = (m.start_state)(0)
  for
    (line, start, pos, end, style) in [
      ("<?", 0, 0, 2, Some("meta")),
      ("xx?>", -2, -2, 0, Some("meta")),
      ("😀ab+", 1, 1, 4, Some("tag")),
      ("foo+", 4, 2, 4, Some("tag")),
      ("x", 0, 4, 4, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(state.token(s), style)
    assert_eq(s.pos, end)
  }
}
