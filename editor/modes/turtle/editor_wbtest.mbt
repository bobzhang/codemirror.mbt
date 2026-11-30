///|
test "signed or past-end editor cursors select directives from the original token start" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/turtle"),
  )
  for
    (line, start, pos, end, k) in [
      ("@prefix", 0, -1, 0, "keyword"),
      ("x@base", 1, 3, 6, "meta"),
      ("@BASE", 0, 9, 9, "meta"),
      ("xy:Z", 0, 1, 2, "variable-3"),
      ("😀a", 0, 0, 1, "keyword"),
      ("😀a", 1, 1, 3, "keyword"),
    ] {
    let state = (m.start_state)(0)
    let stream = @mode.StringStream::new(line)
    stream.start = start
    stream.pos = pos
    assert_eq(state.token(stream), Some(k))
    assert_eq(stream.pos, end)
  }
}
