///|
test "embedded signed cursors use sliced match offsets, raw token text, and a code-unit next" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("erlang"))
  for
    (line, start, pos, end, style) in [
      ("x-spec", 1, -5, 0, Some("attribute")),
      ("x-spec", 1, 1, 6, Some("def")),
      ("xput(y)", 0, 1, 4, Some("tag")),
      ("xput(y)", 1, 1, 4, Some("builtin")),
      ("X", 0, 7, 7, None),
      ("😀", 0, 0, 1, None),
      ("xx->", 2, 2, 4, None),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
