///|
priv struct Editor {
  lex : State
  unit : Int32
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  {
    ..self,
    lex: {
      ..self.lex,
      stack: self.lex.stack.copy(),
      lib_blocks: self.lex.lib_blocks.copy(),
    },
  }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let s : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    line_start: stream.line_start,
  }
  let style = self.lex.read(s)
  stream.pos = s.pos
  style
}

///|
fn dedent(text : String) -> Bool {
  let mut a = @tokenizer.whitespace_end(text, 0)
  let mut b = text.length()
  if text.get(a) == Some('{') && text.get(a + 1) == Some('%') {
    a = @tokenizer.whitespace_end(text, a + 2)
  }
  while b > a && @tokenizer.is_space(text[b - 1]) {
    b -= 1
  }
  if b >= a + 2 && text[b - 2] == '%' && text[b - 1] == '}' {
    b -= 2
    while b > a && @tokenizer.is_space(text[b - 1]) {
      b -= 1
    }
  }
  if b - a == 1 && text[a] is (')' | '}' | ']') {
    return true
  }
  let mut end = a
  while end < b && @lexer.ascii_word(text[end]) {
    end += 1
  }
  if end == a {
    false
  } else {
    text[a:end] is ("end" | "else" | "elsif" | "rescue" | "ensure")
  }
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  Some(
    self.unit *
    (self.lex.current_indent - (if dedent(text_after) { 1 } else { 0 })),
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("crystal", (config, _) => {
    @mode.Mode::new(
      "crystal",
      _ => Editor::{ lex: State::new(), unit: config.indent_unit, },
      has_indent=true,
      electric_input=@js.RegExp::new(
        "(?:\\)|\\}|\\]|end|else|elsif|rescue|ensure)$",
      ),
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-crystal", @mode.ModeSpec::new("crystal"))
}

///|
fn init {
  register()
}
