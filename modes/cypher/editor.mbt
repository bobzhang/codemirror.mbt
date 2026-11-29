///|
priv enum ContextKind {
  Pattern
  Delimiter(UInt16)
}

///|
/// The pinned editor shallow-copies its linked indentation contexts.
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  kind : ContextKind
  mut align : Bool?
}

///|
priv struct CypherState {
  indent_unit : Int32
  mut context : Ctx?
  mut indent : Int32
}

///|
fn CypherState::push(
  self : CypherState,
  kind : ContextKind,
  col : Int32,
) -> Unit {
  self.context = Some({
    prev: self.context,
    indent: self.indent,
    col,
    kind,
    align: None,
  })
}

///|
fn CypherState::pop(self : CypherState) -> Unit {
  if self.context is Some(c) {
    self.indent = c.indent
    self.context = c.prev
  }
}

///|
impl @mode.ModeState for CypherState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CypherState with fn token(self, stream) {
  if stream.sol() {
    if self.context is Some(c) && c.align is None {
      c.align = Some(false)
    }
    self.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let start = stream.pos
  let (end, style) = read_nonspace(stream.string, start, stream.start, _ => 1)
  stream.pos = end
  if style == Some("comment") {
    return style
  }
  if self.context is Some(c) && c.align is None && c.kind is Delimiter(_) {
    c.align = Some(true)
  }
  if style == Some("node") {
    match stream.string.get(start) {
      Some('(') => self.push(Delimiter(')'), stream.column())
      Some('[') => self.push(Delimiter(']'), stream.column())
      Some('{') => self.push(Delimiter('}'), stream.column())
      Some(']' | '}' | ')' as close) => {
        while self.context is Some({ kind: Pattern, .. }) {
          self.pop()
        }
        if self.context is Some({ kind: Delimiter(ch), .. }) && ch == close {
          self.pop()
        }
      }
      Some('.') if self.context is Some({ kind: Pattern, .. }) => self.pop()
      _ => ()
    }
  } else if style is Some("atom" | "string" | "variable") &&
    self.context is Some(c) {
    match c.kind {
      Delimiter('}' | ']') => self.push(Pattern, stream.column())
      Pattern if c.align != Some(true) => {
        c.align = Some(true)
        c.col = stream.column()
      }
      _ => ()
    }
  }
  style
}

///|
impl @mode.ModeState for CypherState with fn indent(self, text_after, _line) {
  let first = text_after.get(0)
  let mut context = self.context
  if first is Some(']' | '}') {
    while context is Some({ kind: Pattern, prev, .. }) {
      context = prev
    }
  }
  guard context is Some(c) else { return Some(0) }
  let closing = c.kind is Delimiter(ch) && first == Some(ch)
  if c.align == Some(true) {
    Some(c.col + (if closing { 0 } else { 1 }))
  } else {
    Some(c.indent + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn cypher_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "cypher",
    _ => {
      let st : CypherState = {
        indent_unit: config.indent_unit,
        context: None,
        indent: 0,
      }
      st
    },
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cypher", cypher_mode)
  @mode.define_mime("application/x-cypher-query", @mode.ModeSpec::new("cypher"))
}

///|
fn init {
  register()
}
