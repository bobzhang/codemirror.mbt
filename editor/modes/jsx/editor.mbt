///|
priv struct Editor {
  js_mode : @mode.Mode
  xml_mode : @mode.Mode
  routing : @shared.Routing[&@mode.ModeState]
}

///|
fn flat_indent(state : &@mode.ModeState) -> Int32 {
  let name = state.get("tagName")
  state.set("tagName", Json::null())
  let result = state.indent("", "")
  state.set("tagName", name)
  result.unwrap_or(0)
}

///|
fn field(j : Json, key : String) -> Json {
  match j {
    Object(o) => o.get(key).unwrap_or(Json::null())
    _ => Json::null()
  }
}

///|
fn call(mode : @mode.Mode, name : String, state : &@mode.ModeState) -> Unit {
  if mode.funcs.get(name) is Some(f) {
    ignore(f(state))
  }
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, routing: self.routing.copy(s => s.copy()), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.routing.read(
    () => (stream.string, stream.pos),
    (child, is_tag) => {
      self.js_mode.stream_funcs.get("expressionAllowed") is Some(f) &&
      is_tag() &&
      f(stream, child) is True
    },
    () => stream.current()[:],
    child => child.token(stream),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, line) {
  self.routing.child().indent(after, line)
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  Some(
    (
      if self.routing.in_javascript() {
        self.js_mode
      } else {
        self.xml_mode
      },
      self.routing.child(),
    ),
  )
}

///|
pub fn jsx_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let xml_mode = @mode.get_mode(config, {
    name: "xml",
    options: @shared.default_xml_options(),
  })
  let js_mode = @mode.get_mode(
    config,
    match spec.get("base") {
      Some(Null) | None => @mode.ModeSpec::new("javascript")
      Some(b) => @mode.ModeSpec::from_json(b)
    },
  )
  @mode.Mode::new(
    "jsx",
    _ => {
      let routing = @shared.Routing::new(
        @mode.start_state(js_mode),
        enter_xml=(child, is_xml) => {
          if is_xml {
            call(xml_mode, "skipAttribute", child)
            @mode.start_state(xml_mode, base=flat_indent(child))
          } else {
            @mode.start_state(xml_mode, base=child.indent("", "").unwrap_or(0))
          }
        },
        skip_expression=child => call(js_mode, "skipExpression", child),
        enter_js=(child, parent, in_tag, ends_tag) => {
          call(xml_mode, "skipAttribute", child)
          let flat = flat_indent(child)
          let cx = child.get("context")
          let base = @shared.expression_indent(
            flat,
            config.indent_unit,
            in_tag(),
            ends_tag,
            !(cx is Null),
            () => {
              let mut context = cx
              while !(field(context, "prev") is Null) &&
                    !(field(context, "startOfLine") is True) {
                context = field(context, "prev")
              }
              field(context, "startOfLine") is True
            },
            () => {
              match parent {
                Some(p) =>
                  match field(p.get("lexical"), "indented") {
                    Number(n, ..) => Some(n.to_int())
                    _ => None
                  }
                None => None
              }
            },
          )
          @mode.start_state(js_mode, base~)
        },
        xml_open=child => !(child.get("context") is Null),
      )
      let editor : Editor = { js_mode, xml_mode, routing, }
      editor
    },
    has_inner_mode=true,
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("jsx", jsx_mode)
  @mode.define_mime("text/jsx", @mode.ModeSpec::new("jsx"))
  @mode.define_mime("text/typescript-jsx", {
    name: "jsx",
    options: { "base": { "name": "javascript", "typescript": true } },
  })
}

///|
fn init {
  register()
}
