///|
test "embedded dialect words use their raw token start" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ocaml"),
  )
  for
    (line, start, pos, end, style) in [
      ("xlet", 1, 2, 4, Some("keyword")),
      ("int", 0, 6, 6, Some("type")),
      ("😀let", 1, 1, 5, Some("variable")),
      ("x", 0, -2, -1, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    let st = (m.start_state)(0)
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}

///|
test "register restores the stock vocabulary after an editor customizes a MIME" {
  let spec = @mode.mime_spec("text/x-ocaml").unwrap()
  guard spec.get("extraWords") is Some(Object(words)) else {
    fail("missing OCaml word table")
  }
  words["int"] = Json::string("custom")
  let changed = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ocaml"),
  )
  assert_eq(
    (changed.start_state)(0).token(@mode.StringStream::new("int")),
    Some("custom"),
  )
  register()
  let restored = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ocaml"),
  )
  assert_eq(
    (restored.start_state)(0).token(@mode.StringStream::new("int")),
    Some("type"),
  )
}
