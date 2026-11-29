///|
priv struct Ctx {
  prev : Ctx?
  align : Int32?
  indented : Int32
}

///|
priv struct Editor {
  lex : State
  indent_unit : Int32
  mut context : Ctx?
  mut indented : Int32
}

///|
fn push_context(state : Editor, stream : @mode.StringStream) -> Unit {
  let align = if ({
      let p = @tokenizer.whitespace_end(
        stream.string,
        index_at(stream.string, stream.pos),
      )
      p == stream.string.length() ||
      (
        stream.string.get(p) == Some('/') &&
        stream.string.get(p + 1) is Some('/' | '*')
      )
    }) {
    None
  } else {
    Some(stream.column() + 1)
  }
  state.context = Some({ prev: state.context, align, indented: state.indented, })
}

///|
fn pop_context(state : Editor) -> Unit {
  match state.context {
    Some(c) => {
      state.indented = c.indented
      state.context = c.prev
    }
    None => ()
  }
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, lex: { ..self.lex, stack: self.lex.stack.copy(), }, }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  if stream.sol() && !(self.lex.stack.last() is Some(Str(_, _) | Comment)) {
    self.indented = stream.indentation()
  }
  let cursor : Cursor = {
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
  }
  let style = self.lex.read(cursor)
  stream.pos = cursor.pos
  if style == Some("punctuation") {
    let line = stream.string
    for i in index_at(line, stream.start)..<index_at(line, stream.pos) {
      match line[i] {
        '(' | '[' | '{' => {
          push_context(self, stream)
          break
        }
        ')' | ']' | '}' => {
          pop_context(self)
          break
        }
        _ => ()
      }
    }
  }
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _line) {
  match self.context {
    None => Some(0)
    Some(cx) => {
      let closing = text_after.get(0) is Some(']' | '}' | ')')
      match cx.align {
        Some(a) => Some(a - (if closing { 1 } else { 0 }))
        None => Some(cx.indented + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "indented" => Json::number(self.indented.to_double())
    "prev" =>
      match self.lex.prev {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn swift_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "swift",
    _ => {
      let st : Editor = {
        indent_unit: config.indent_unit,
        lex: State::new(),
        context: None,
        indented: 0,
      }
      st
    },
    has_indent=true,
    electric_input=@js.RegExp::new("^\\s*[\\)\\}\\]]$"),
    line_comment="//",
    block_comment_start="/*",
    block_comment_end="*/",
    props={
      "fold": Json::string("brace"),
      "closeBrackets": Json::string("()[]{}''\"\"``"),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("swift", swift_mode)
  @mode.define_mime("text/x-swift", @mode.ModeSpec::new("swift"))
}

///|
fn init {
  register()
}
