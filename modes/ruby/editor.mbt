///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, tokenize: self.tokenize.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let input : Input = {
    physical: stream.string[:],
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
    line_start: stream.line_start,
    punc: None,
  }
  let style = self.read_token(input, () => stream.indentation(), () => {
    stream.column()
  })
  stream.pos = input.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  self.indent(text_after)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    // Only the depth of the tokenizer stack is observable from outside.
    "tokenize" => Json::array(self.tokenize.map(_ => Json::string("tokenize")))
    "indented" => Json::number(self.indented.to_double())
    "continuedLine" => Json::boolean(self.continued_line)
    "varList" => Json::boolean(self.var_list)
    // Whether `context.prev` is set (read by the slim mode).
    "context.prev" => Json::boolean(self.context.prev is Some(_))
    "lastTok" =>
      match self.last_tok {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn ruby_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "ruby",
    _ => State::new(indent_unit=config.indent_unit),
    has_indent=true,
    electric_input=@js.RegExp::new("^\\s*(?:end|rescue|elsif|else|\\})$"),
    line_comment="#",
    props={ "fold": Json::string("indent") },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ruby", ruby_mode)
  @mode.define_mime("text/x-ruby", @mode.ModeSpec::new("ruby"))
  let hint = @js.JsVal::array()
  for w in keyword_list {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "ruby", hint)
}

///|
fn init {
  register()
}
