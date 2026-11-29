///|
test "raw embedded cursors preserve regex offsets and retain a base scope" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sass"))
  for
    (line, pos, start, end, style) in [
      ("xtrue", -4, -4, 0, Some("keyword")),
      ("😀.item", 1, 1, 2, None),
      ("xword", 7, 0, 7, None),
      ("xxcolor: red", 3, 2, 7, Some("property")),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.start = start
    stream.pos = pos
    let state = (m.start_state)(0)
    assert_eq(state.token(stream), style)
    assert_eq(stream.pos, end)
    assert_true(state.indent("", "") is Some(_))
  }
}

///|
test "Sass editor reads registered CSS MIME tables at mode construction" {
  let original = @mode.mime_spec("text/css").unwrap()
  defer @mode.define_mime("text/css", original)
  let colors : Map[String, Json] = { "my-tint": false }
  @mode.define_mime(
    "text/css",
    @mode.ModeSpec::new("css", options={
      "propertyKeywords": { "my-prop": true },
      "colorKeywords": Json::object(colors),
    }),
  )
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sass"))
  colors.clear()
  let st = (m.start_state)(0)
  let s = @mode.StringStream::new("my-prop: my-tint")
  assert_eq(st.token(s), Some("property"))
  s.start = s.pos
  assert_eq(st.token(s), Some("operator"))
  s.start = s.pos
  assert_eq(st.token(s), None)
  s.start = s.pos
  assert_eq(st.token(s), Some("keyword"))
  assert_eq(s.pos, s.string.length())
}

///|
test "nested groups use the editor's actual CSS property names" {
  let original = @mode.mime_spec("text/css").unwrap()
  defer @mode.define_mime("text/css", original)
  @mode.define_mime(
    "text/css",
    @mode.ModeSpec::new("css", options={
      "propertyKeywords": { "bundle-item": true, "undefined-first": true },
    }),
  )
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("sass"),
  )
  let st = (mode.start_state)(0)
  for
    (line, k) in [
      ("first: 1", "property"),
      ("bundle:", "property"),
      ("item: 2", "property"),
      ("other:", "property"),
      ("first: 1", "tag"),
    ] {
    let s = @mode.StringStream::new(line)
    assert_eq((line, st.token(s)), (line, Some(k)))
    while !s.eol() {
      s.start = s.pos
      ignore(st.token(s))
    }
  }
}
