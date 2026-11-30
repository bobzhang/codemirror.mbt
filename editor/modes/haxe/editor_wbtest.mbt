///|
test "raw embedded Haxe/HXML positions and a copied multiline string" {
  for
    (mode, line, start, pos, end, k) in [
      ("haxe", "xclass", 1, 3, 6, "keyword"),
      ("haxe", "😀x", 1, 1, 3, "variable"),
      ("haxe", "x", -4, -4, -3, "variable"),
      ("haxe", "", 8, 8, 8, "variable"),
      ("hxml", "--define", 0, 0, 8, "keyword a"),
    ] {
    let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new(mode))
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), Some(k))
    assert_eq(s.pos, end)
  }
  let h = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("haxe"))
  let st = (h.start_state)(0)
  ignore(st.token(@mode.StringStream::new("'open")))
  let fork = st.copy()
  assert_eq(fork.token(@mode.StringStream::new("end'")), Some("string"))
  assert_eq(st.token(@mode.StringStream::new("let")), Some("string"))
}
