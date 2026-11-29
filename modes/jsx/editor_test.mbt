///|
test "JSX preserves a custom editor base and its stream state" {
  let child = @mode.Mode::stateless("portable-jsx-custom-base", stream => {
    stream.skip_to_end()
    Some("custom")
  })
  @mode.define_mode("portable-jsx-custom-base", (_, _) => child)
  let mode = @jsx.jsx_mode(@mode.ModeConfig::new(), {
    name: "jsx",
    options: { "base": "portable-jsx-custom-base" },
  })
  let state = @mode.start_state(mode)
  let line = @mode.StringStream::new("<Component/>")
  assert_eq(state.token(line), Some("custom"))
  assert_eq(line.pos, 12)
  assert_eq(state.inner_mode().unwrap().0.name, "portable-jsx-custom-base")
}

///|
test "raw JSX comment openers use the editor stream’s signed slice" {
  let mode = @jsx.jsx_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("jsx"))
  let state = @mode.start_state(mode)
  let line = @mode.StringStream::new("<A")
  assert_eq(state.token(line), None)
  assert_eq(state.token(line), Some("tag bracket"))
  line.start = line.pos
  assert_eq(state.token(line), Some("tag"))
  let signed = @mode.StringStream::new("  /*x*/ z")
  signed.pos = -7
  signed.start = -7
  assert_eq(state.token(signed), Some("comment"))
  assert_eq(signed.pos, -2)
  for
    sample in [
      ("abc//", -2, -1),
      ("//z", -8, -4),
      ("abc/*", -2, 0),
      ("/*z*/", -8, -3),
    ] {
    let (text, from, end) = sample
    let copy = state.copy()
    let signed = @mode.StringStream::new(text)
    signed.start = from
    signed.pos = from
    assert_eq(copy.token(signed), Some("attribute"))
    assert_eq(signed.pos, end)
    let next = @mode.StringStream::new(">")
    assert_eq(copy.token(next), Some("tag bracket"))
    assert_eq(next.pos, 1)
  }
}

///|
test "JSX uses a registered MoonBit base's expression callbacks" {
  let allowed = []
  let skipped = []
  let child = @mode.Mode::stateless("portable-jsx-moonbit-hooks", stream => {
    ignore(stream.next())
    Some("custom")
  })
  child.stream_funcs["expressionAllowed"] = (stream, _) => {
    allowed.push(stream.pos)
    Json::boolean(true)
  }
  child.funcs["skipExpression"] = _ => {
    skipped.push(true)
    Json::null()
  }
  @mode.define_mode(child.name, (_, _) => child)
  let mode = @jsx.jsx_mode(@mode.ModeConfig::new(), {
    name: "jsx",
    options: { "base": Json::string(child.name) },
  })
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("<A/>x")
  assert_eq(state.token(stream), None)
  assert_eq(state.inner_mode().unwrap().0.name, "xml")
  assert_eq(allowed, [0])
  assert_eq(skipped, [true])
  while stream.pos < 4 {
    stream.start = stream.pos
    ignore(state.token(stream))
  }
  assert_eq(state.inner_mode().unwrap().0.name, child.name)
  stream.start = stream.pos
  assert_eq(state.token(stream), Some("custom"))
  let generic = @mode.StringStream::new("<T,>(x: T)")
  assert_eq(@mode.start_state(mode).token(generic), Some("custom"))
  assert_eq(allowed, [0])
  assert_eq(skipped, [true])
}

///|
priv struct ObservedState {
  inner : &@mode.ModeState
  reads : Array[String]
}

///|
impl @mode.ModeState for ObservedState with fn copy(self) {
  { ..self, inner: self.inner.copy(), }
}

///|
impl @mode.ModeState for ObservedState with fn token(self, stream) {
  self.inner.token(stream)
}

///|
impl @mode.ModeState for ObservedState with fn get(self, key) {
  self.reads.push(key)
  self.inner.get(key)
}

///|
test "the built-in expression callback still honors a wrapped base state's getters" {
  let config = @mode.ModeConfig::new()
  let js = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
  let reads = []
  let wrapped = @mode.Mode::new("portable-jsx-borrowed-predicate", base => ObservedState::{
    inner: @mode.start_state(js, base~),
    reads,
  })
  wrapped.stream_funcs["expressionAllowed"] = js.stream_funcs["expressionAllowed"]
  @mode.define_mode(wrapped.name, (_, _) => wrapped)
  let editor = @jsx.jsx_mode(config, {
    name: "jsx",
    options: { "base": Json::string(wrapped.name) },
  })
  let state = @mode.start_state(editor)
  assert_eq(
    state.token(@mode.StringStream::new("<T,>(x:T)=>x")),
    Some("operator"),
  )
  assert_eq(reads.length(), 0)
  ignore(@mode.start_state(editor).token(@mode.StringStream::new("<A/>")))
  assert_true(reads.contains("tokenizeIsBase"))
}

///|
priv struct XmlCallbackState {
  advance_during_indent : Bool
  mut stream : @mode.StringStream?
}

///|
impl @mode.ModeState for XmlCallbackState with fn copy(self) {
  { ..self, stream: None, }
}

///|
impl @mode.ModeState for XmlCallbackState with fn token(self, stream) {
  self.stream = Some(stream)
  ignore(stream.next())
  Some("tag bracket")
}

///|
impl @mode.ModeState for XmlCallbackState with fn get(self, key) {
  if key == "context" {
    if self.advance_during_indent {
      return { "startOfLine": true }
    }
    if self.stream is Some(stream) {
      stream.skip_to_end()
    }
  }
  Json::null()
}

///|
impl @mode.ModeState for XmlCallbackState with fn indent(self, _, _) {
  if self.advance_during_indent && self.stream is Some(stream) {
    stream.skip_to_end()
  }
  Some(10)
}

///|
test "JSX preserves the live cursor when XML context or indent advances it" {
  defer @mode.define_mode("xml", @xml.xml_mode)
  for during_indent in [false, true] {
    @mode.define_mode("xml", (_, _) => {
      @mode.Mode::new(
        "xml",
        _ => XmlCallbackState::{
          advance_during_indent: during_indent,
          stream: None,
        },
        has_indent=true,
      )
    })
    let editor = @jsx.jsx_mode(
      @mode.ModeConfig::new(indent_unit=2),
      @mode.ModeSpec::new("jsx"),
    )
    let state = @mode.start_state(editor)
    let stream = @mode.StringStream::new(
      if during_indent {
        "<A>{x}>"
      } else {
        "<>tail"
      },
    )
    assert_eq(state.token(stream), None)
    assert_eq(state.token(stream), Some("tag bracket"))
    stream.start = stream.pos
    assert_eq(state.token(stream), Some("tag bracket"))
    if during_indent {
      stream.start = stream.pos
      assert_eq(state.token(stream), Some("tag bracket"))
      stream.start = stream.pos
      assert_eq(state.token(stream), None)
      assert_eq(state.indent("", ""), Some(10))
    }
    assert_eq(stream.pos, stream.string.length())
  }
}
