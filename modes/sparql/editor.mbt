///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv struct SparqlState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  lex : State
  mut context : Ctx?
  mut indent : Int32
}

///|
fn push_context(state : SparqlState, type_ : String, col : Int32) -> Unit {
  state.context = Some({
    prev: state.context,
    indent: state.indent,
    col,
    type_,
    align: None,
  })
}

///|
fn pop_context(state : SparqlState) -> Unit {
  match state.context {
    Some(c) => {
      state.indent = c.indent
      state.context = c.prev
    }
    None => ()
  }
}

///|
impl @mode.ModeState for SparqlState with fn copy(self) {
  { ..self, lex: { ..self.lex, }, }
}

///|
impl @mode.ModeState for SparqlState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    match state.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
    state.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let pos = stream.pos
  let base = state.lex.quote is None
  let (end, style) = state.lex.read(stream.string, pos, stream.start, None)
  stream.pos = end
  if base {
    state.cur_punc.val = if style == Some("bracket") {
      Some(stream.string[pos:pos + 1].to_owned())
    } else {
      None
    }
  }
  if style != Some("comment") {
    match state.context {
      Some(c) if c.align is None && c.type_ != "pattern" => c.align = Some(true)
      _ => ()
    }
  }
  let is_pattern = fn() {
    match state.context {
      Some(c) => c.type_ == "pattern"
      None => false
    }
  }
  match state.cur_punc.val {
    Some("(") => push_context(state, ")", stream.column())
    Some("[") => push_context(state, "]", stream.column())
    Some("{") => push_context(state, "}", stream.column())
    Some("]" | "}" | ")" as p) => {
      while is_pattern() {
        pop_context(state)
      }
      match state.context {
        Some(c) if c.type_ == p => {
          pop_context(state)
          if p == "}" && is_pattern() {
            pop_context(state)
          }
        }
        _ => ()
      }
    }
    Some(".") if is_pattern() => pop_context(state)
    _ =>
      if style is Some("atom" | "string" | "variable" | "variable-2") {
        match state.context {
          Some(c) =>
            if c.type_ == "}" || c.type_ == "]" {
              push_context(state, "pattern", stream.column())
            } else if c.type_ == "pattern" && c.align != Some(true) {
              c.align = Some(true)
              c.col = stream.column()
            }
          None => ()
        }
      }
  }
  style
}

///|
impl @mode.ModeState for SparqlState with fn indent(self, text_after, _line) {
  let first_char = text_after.get(0)
  let mut context = self.context
  if first_char is Some(']' | '}') {
    while context is Some(c) && c.type_ == "pattern" {
      context = c.prev
    }
  }
  match context {
    None => Some(0)
    Some(c) => {
      let closing = c.type_.length() == 1 && first_char == Some(c.type_[0])
      if c.type_ == "pattern" {
        Some(c.col)
      } else if c.align == Some(true) {
        Some(c.col + (if closing { 0 } else { 1 }))
      } else {
        Some(c.indent + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sparql", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "sparql",
      _ => {
        let st : SparqlState = {
          indent_unit: config.indent_unit,
          cur_punc,
          lex: State::new(),
          context: None,
          indent: 0,
        }
        st
      },
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("application/sparql-query", @mode.ModeSpec::new("sparql"))
}

///|
fn init {
  register()
}
