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
        @lexer.token_view(stream.string[:], stream.pos, stream.pos).start_offset(),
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
  { ..self, lex: self.lex.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  if stream.sol() && !self.lex.in_literal() {
    self.indented = stream.indentation()
  }
  let (end, style) = self.lex.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  if style == Some("punctuation") {
    let line = stream.string
    let current = @lexer.token_view(line[:], stream.start, stream.pos)
    for i in 0..<current.length() {
      match current[i] {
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
      match self.lex.previous() {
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
    electric_input=@mode.ElectricInput::new("^\\s*[\\)\\}\\]]$"),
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
