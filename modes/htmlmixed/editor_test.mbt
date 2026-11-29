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
