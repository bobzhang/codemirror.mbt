///|
fn scan_line(
  state : &@mode.ModeState,
  line : String,
  tab_size : Int32,
  hidden~ : Int32 = 0,
) -> Array[(Int32, Int32, String, String?)] raise {
  let stream = @mode.StringStream::new(line, tab_size~)
  stream.start = hidden
  stream.pos = hidden
  stream.line_start = hidden
  let tokens = []
  while !stream.eol() {
    let style = state.token(stream)
    assert_true(
      stream.start < stream.pos && stream.pos <= line.length(),
      msg=line,
    )
    tokens.push((stream.start, stream.pos, stream.current(), style))
    stream.start = stream.pos
  }
  tokens
}

///|
test "Slim uses each physical line's UTF-16 offset for a Markdown fence" {
  @slim.register()
  @markdown.register()
  @go.register()
  @cmake.register()
  for
    (size, fence, indent) in [
      (4, "    ", "\t"),
      (8, "\t", "        "),
      (4, "  ", " \t"),
      (4, "    ", "    "),
    ] {
    let mode = @mode.get_mode(
      @mode.ModeConfig::new(tab_size=size),
      @mode.ModeSpec::new("slim"),
    )
    let go = @mode.start_state(mode)
    ignore(scan_line(go, "markdown:", size))
    ignore(scan_line(go, fence + "~~~go", size))
    let start = indent.length()
    assert_eq(scan_line(go, indent + "var 😀x", size), [
      (0, start, indent, None),
      (start, start + 3, "var", Some("keyword")),
      (start + 3, start + 4, " ", None),
      (start + 4, start + 7, "😀x", Some("variable")),
    ])
    let cmake = @mode.start_state(mode)
    ignore(scan_line(cmake, "markdown:", size))
    ignore(scan_line(cmake, fence + "~~~cmake", size))
    assert_eq(
      scan_line(cmake, indent + "message(1)", size)[1],
      (start, start + 7, "message", Some("def")),
    )
  }
}

///|
test "Slim respects the containing mode's hidden prefix and tab stops" {
  @slim.register()
  @markdown.register()
  @go.register()
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(tab_size=4),
    @mode.ModeSpec::new("slim"),
  )
  let state = @mode.start_state(mode)
  ignore(scan_line(state, "> markdown:", 4, hidden=2))
  ignore(scan_line(state, ">     ~~~go", 4, hidden=2))
  assert_eq(scan_line(state, ">   \tvar", 4, hidden=2), [
    (2, 5, "  \t", None),
    (5, 8, "var", Some("keyword")),
  ])
}

///|
test "Slim dedents after unstyled embedded text" {
  @slim.register()
  @markdown.register()
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("slim"),
  )
  let state = @mode.start_state(mode)
  ignore(scan_line(state, "markdown:", 4))
  ignore(scan_line(state, "\tfoo_bar_baz", 4))
  assert_eq(scan_line(state, "p", 4), [(0, 1, "p", Some("tag"))])
}

///|
test "Pug can delegate to Slim before the hidden indentation is consumed" {
  @pug.register()
  @slim.register()
  @markdown.register()
  @cmake.register()
  let m = @mode.get_mode(
    @mode.ModeConfig::new(tab_size=4),
    @mode.ModeSpec::new("pug"),
  )
  let state = @mode.start_state(m)
  for line in [":slim", "  markdown:", "      ~~~cmake"] {
    ignore(scan_line(state, line, 4))
  }
  let tokens = scan_line(state, "  \t  message(1)", 4)
  assert_true(tokens.contains((5, 12, "message", Some("def"))))
  for indent in ["\t", " ", "  ", "    "] {
    let filter = @mode.start_state(m)
    ignore(scan_line(filter, ":slim", 4))
    let tag = scan_line(filter, indent + "p Hello", 4)
    let start = indent.length()
    assert_true(tag.contains((start, start + 1, "p", Some("tag"))))
    assert_true(tag.contains((start + 2, start + 7, "Hello", None)))
  }
}

///|
test "Pug resolves its offset when Markdown has already consumed indentation" {
  @slim.register()
  @markdown.register()
  @pug.register()
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(tab_size=4),
    @mode.ModeSpec::new("slim"),
  )
  let state = @mode.start_state(mode)
  for line in ["markdown:", "  ~~~pug", "  :slim"] {
    ignore(scan_line(state, line, 4))
  }
  for text in ["Hello", "World"] {
    let tokens = scan_line(state, "    p " + text, 4)
    assert_true(tokens.contains((4, 5, "p", Some("tag"))))
    assert_true(tokens.contains((6, 11, text, None)))
  }
}

///|
test "an embedded signed start keeps the stream's cached column during dedentation" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("slim"),
  )
  let st = @mode.start_state(mode)
  let s = @mode.StringStream::new("|")
  s.start = -1
  ignore(st.token(s))
  while !s.eol() {
    s.start = s.pos
    ignore(st.token(s))
  }
  assert_eq(st.token(@mode.StringStream::new("p")), Some("tag"))
}
