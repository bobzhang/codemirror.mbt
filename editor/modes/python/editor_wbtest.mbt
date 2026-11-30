///|
test "embedded streams preserve raw signed cursors and code-unit fallback" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python", options={ "version": 2 }),
  )
  for
    (line, start, pos, end, style) in [
      ("😀a", 0, 0, 1, Some("error")),
      ("😀a", 1, 1, 2, Some("error")),
      ("xif", 1, -2, 0, Some("keyword")),
      ("x", 0, 4, 4, Some("error")),
      ("  if", 1, 2, 4, Some("keyword")),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.start = start
    let state = (m.start_state)(0)
    assert_eq(state.token(stream), style)
    assert_eq(stream.pos, end)
  }
}

///|
test "custom patterns match positive lengths at the token cursor" {
  let global = @js.RegExp::new("%%", flags="g")
  global.set_last_index(2)
  let matcher = regexp_matcher(global)
  assert_eq(matcher("a %%", 0), None)
  assert_eq(matcher("a %%", 2), Some(2))
  assert_eq(global.last_index(), 2)
  let m = python_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python", options={ "identifiers": "^[a-z]*" }),
  )
  let st = (m.start_state)(0)
  let s = @mode.StringStream::new("?")
  assert_eq(st.token(s), Some("error"))
  assert_eq(s.pos, 1)
}

///|
test "embedded strings match delimiters before advancing negative cursors" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("python"))
  let st = (m.start_state)(0)
  ignore(st.token(@mode.StringStream::new("\"\"\"open")))
  let s = @mode.StringStream::new("a\"\"\"z")
  s.pos = -4
  assert_eq(st.token(s), Some("string"))
  assert_eq(s.pos, -1)
  assert_eq(st.indent("", ""), Some(0))
}

///|
test "embedded f-string treats a lone brace at a signed offset as an error" {
  let m = python_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("python"))
  let st = (m.start_state)(0)
  ignore(st.token(@mode.StringStream::new("f'''open")))
  let s = @mode.StringStream::new("}'''x")
  s.start = -5
  s.pos = -5
  assert_eq(st.token(s), Some("error"))
  assert_eq(s.pos, -4)
  assert_eq(st.indent("", ""), None)
}

///|
test "editor indentation uses visual bracket columns and returns CodeMirror's raw hint" {
  let mode = python_mode(
    @mode.ModeConfig::new(indent_unit=3),
    @mode.ModeSpec::new("python", options={ "hangingIndent": 5 }),
  )
  let st = (mode.start_state)(0)
  fn scan(line : String) -> Unit {
    let s = @mode.StringStream::new(line, tab_size=4)
    while !s.eol() {
      s.start = s.pos
      ignore(st.token(s))
    }
  }
  scan("def f():")
  assert_eq(st.indent("x", ""), Some(3))
  assert_eq(st.indent("else:", ""), Some(-2))
  assert_eq(st.indent("except:", ""), Some(3))
  scan("\tcall(𠮷,")
  assert_eq(st.indent("item", ""), Some(9))
  assert_eq(st.indent(")", ""), Some(8))
  scan("\t)")
  scan("\tif other:")
  scan("\t\tvalue = ( # next")
  assert_eq(st.indent("item", ""), Some(13))
  assert_eq(st.indent(")", ""), Some(8))
}

///|
test "a custom single-code-unit identifier stays in the editor while portable spans cover the scalar" {
  let m = python_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python", options={ "identifiers": "^." }),
  )
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("😀")
  assert_eq(state.token(line), Some("variable"))
  assert_eq(line.pos, 1)
  line.start = line.pos
  assert_eq(state.token(line), Some("variable"))
  assert_eq(line.pos, 2)
  assert_eq(State::new().tokenize_line("😀")[0].end, 2)
  let cython = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-cython"),
  )
  assert_eq(
    @mode.start_state(cython).token(@mode.StringStream::new("cdef")),
    Some("keyword"),
  )
}
