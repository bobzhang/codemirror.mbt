///|
test "the null mode is registered at start-up" {
  assert_eq(@mode.has_mode("null"), true)
  assert_eq(@mode.mime_spec("text/plain").map(s => s.name), Some("null"))
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("null"),
  )
  assert_eq(mode.name, "null")
  assert_eq(mode.has_state, false)
  let st = @mode.StringStream::new("some text")
  assert_eq(@mode.start_state(mode).token(st), None)
  assert_eq(st.eol(), true)
}

///|
test "resolve_mode: registered MIME types, then +xml and +json suffixes" {
  @mode.define_mime(
    "text/x-registry-test",
    @mode.ModeSpec::new("registry-test", options={ "a": 1, "b": "x" }),
  )
  let r = @mode.resolve_mode(@mode.ModeSpec::new("text/x-registry-test"))
  assert_eq(r.name, "registry-test")
  json_inspect(r.options, content={ "a": 1, "b": "x" })
  let r = @mode.resolve_mode(
    @mode.ModeSpec::new("text/x-registry-test", options={ "b": "y", "c": true }),
  )
  json_inspect(r.options, content={ "a": 1, "b": "y", "c": true })
  @mode.define_mime("application/xml", @mode.ModeSpec::new("registry-xml"))
  @mode.define_mime("application/json", @mode.ModeSpec::new("registry-json"))
  let name = (s : String) => @mode.resolve_mode(@mode.ModeSpec::new(s)).name
  assert_eq(name("image/svg+xml"), "registry-xml")
  assert_eq(name("application/ld+json"), "registry-json")
  assert_eq(name("a_1-b/c_2-d+xml"), "registry-xml")
  // The suffix test needs one slash between two runs of word characters or
  // hyphens, and a lowercase suffix ending the string.
  assert_eq(name("application/vnd.api+json"), "application/vnd.api+json")
  assert_eq(name("image/svg+XML"), "image/svg+XML")
  assert_eq(name("image/svg+xml\n"), "image/svg+xml\n")
  assert_eq(name("/svg+xml"), "/svg+xml")
  assert_eq(name("image/+xml"), "image/+xml")
  assert_eq(name("a/b/c+xml"), "a/b/c+xml")
  assert_eq(name("é/svg+xml"), "é/svg+xml")
  assert_eq(name("image/svg+xmlx"), "image/svg+xmlx")
  // Options turn the suffix fallback off.
  let r = @mode.resolve_mode(
    @mode.ModeSpec::new("image/svg+xml", options={ "x": 1 }),
  )
  assert_eq(r.name, "image/svg+xml")
  // A registered MIME type wins over the suffix.
  @mode.define_mime("image/x-registry+xml", @mode.ModeSpec::new("registry-own"))
  assert_eq(name("image/x-registry+xml"), "registry-own")
}

///|
test "get_mode falls back to text/plain and applies extensions" {
  let config = @mode.ModeConfig::new()
  assert_eq(
    @mode.get_mode(config, @mode.ModeSpec::new("no-such-registry-mode")).name,
    "null",
  )
  @mode.define_mode("registry-ext", (_, _) => {
    @mode.Mode::new("x", _ => @mode.start_state(@mode.null_mode()))
  })
  @mode.extend_mode("registry-ext", { "lineComment": "#", "fold": "indent" })
  let mode = @mode.get_mode(
    config,
    @mode.ModeSpec::new("registry-ext", options={
      "helperType": "h",
      "modeProps": { "blockCommentStart": "/*" },
    }),
  )
  assert_eq(mode.name, "registry-ext")
  assert_eq(mode.line_comment, Some("#"))
  assert_eq(mode.block_comment_start, Some("/*"))
  assert_eq(mode.helper_type, Some("h"))
  json_inspect(mode.get_prop("fold").unwrap(), content="indent")
}
