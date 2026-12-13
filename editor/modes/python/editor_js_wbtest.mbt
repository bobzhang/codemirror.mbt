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
}

///|
test "parse_version_portable matches JS parseFloat" {
  let samples = [
    "", "2", "2.", ".5", "-.5", "+2", "+.5e1", "2.e1", "2.7.18", "  +2.7x", "2e+",
    "3.11", "Infinity", "+Infinity", "-Infinity", "1e999", "-1e999", "1e-999", "-1e-999",
    "invalid", "  \t\u{00A0}2.5",
  ]
  for s in samples {
    let a = parse_version_portable(s)
    let b = @js.parse_float(s)
    if b.is_nan() {
      assert_true(a.is_nan(), msg=s)
    } else {
      assert_eq(a, b, msg=s)
    }
  }
}

///|
test "word_pattern_portable matches JS word_pattern on literal words" {
  let words = ["foo-bar", "async", ""]
  let portable = word_pattern_portable(words)
  let js = word_pattern(words)
  for line in ["foo-bar ", "foo-barx", "xasync", "x ", "async!", ""] {
    for pos in -2..<=(line.length() + 1) {
      assert_eq(portable(line, pos), js(line, pos), msg="\{line}@\{pos}")
    }
  }
}
