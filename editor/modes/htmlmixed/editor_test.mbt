///|
test "standalone routing matches editor starts, ends, styles and indentation" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=3),
    @mode.ModeSpec::new("text/html"),
  )
  let live = @mode.start_state(mode)
  let portable = @htmlmixed.State::new(indent_unit=3)
  for
    line in [
      "<script>-->x()</script>", "\t<main><script", " type='module'>function run(x) {",
      "\t return x+'😀'", "}</SCRIPT><style>p, .test {", "  color: red", "}</style>",
      "<script type='application/json'>{\"a\":42}</script><p>😀</p>", "<STYLE type=\"application/x-bogus\">🍊</STYLE></main>",
    ] {
    let input = @mode.StringStream::new(line, tab_size=4)
    let expected = []
    let mut stalls = 0
    while !input.eol() {
      input.start = input.pos
      let style = live.token(input)
      if input.pos == input.start {
        stalls += 1
        assert_true(stalls < 4)
      } else {
        expected.push((input.start, input.pos, style))
        stalls = 0
      }
    }
    assert_eq(
      portable
      .tokenize_line(line, tab_size=4)
      .map(t => (t.start, t.end, t.style)),
      expected,
    )
    for after in ["x", "}", " </script>"] {
      assert_eq(
        portable.indent(after, full_line=after),
        live.indent(after, after),
      )
    }
  }
}

///|
test "the upstream editor allows async lookahead to extend beyond a script close" {
  let editor = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("text/html")),
  )
  let stream = @mode.StringStream::new("<script>async /*</script>*/ f")
  let mut async_style = None
  while !stream.eol() {
    stream.start = stream.pos
    let style = editor.token(stream)
    if stream.current() == "async" {
      async_style = style
    }
  }
  assert_eq(async_style, Some("keyword"))
}

///|
test "a past-EOL embedded token stays rewound when its partial delimiter cannot replay" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("text/html")),
  )
  let opening = @mode.StringStream::new("<style>")
  while !opening.eol() {
    opening.start = opening.pos
    ignore(state.token(opening))
  }
  let stream = @mode.StringStream::new("x<")
  stream.pos = 3
  assert_eq(state.token(stream), Some("tag"))
  assert_eq(stream.pos, 1)
}

///|
test "unconditional custom tags and scriptTypes route on every target" {
  let cases : Array[(Map[String, Json], String, String)] = [
    (
      { "tags": { "custom": [[Json::null(), Json::null(), "css"]] } },
      "<custom>p { color: red; }</custom>",
      "css",
    ),
    (
      { "tags": { "custom": [[Json::null(), ".*", "css"]] } },
      "<custom>p { color: red; }</custom>",
      "css",
    ),
    (
      { "tags": { "custom": [["", ".*", "css"]] } },
      "<custom>p { color: red; }</custom>",
      "css",
    ),
    (
      { "tags": { "custom": [[false, ".*", "css"]] } },
      "<custom>p { color: red; }</custom>",
      "css",
    ),
    (
      { "tags": { "custom": [["type", Json::null(), "css"]] } },
      "<custom type='ignored'>p { color: red; }</custom>",
      "css",
    ),
    (
      { "scriptTypes": [{ "matches": Json::null(), "mode": "css" }] },
      "<script type='text/plain'>p { color: red; }</script>",
      "css",
    ),
  ]
  for entry in cases {
    let (options, src, expected_inner) = entry
    let mode = @mode.get_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("htmlmixed", options~),
    )
    let state = @mode.start_state(mode)
    let stream = @mode.StringStream::new(src)
    let mut saw_inner = false
    while !stream.eol() {
      stream.start = stream.pos
      ignore(state.token(stream))
      if state.get("localMode") == { "name": Json::string(expected_inner) } {
        saw_inner = true
      }
    }
    assert_true(saw_inner, msg=src)
  }
}
