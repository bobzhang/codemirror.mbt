///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.sol(),
    _ => 1,
    end => @js.str_slice(stream.string, stream.start, end),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  self.indent(text_after)
}

///|
fn word_object(list : String) -> Json {
  let words = Map([])
  for w in list.split(" ") {
    words[w.to_owned()] = Json::boolean(true)
  }
  Json::object(words)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("modelica", (config, spec) => {
    let styles = Map([])
    for
      (key, style) in [
        ("atoms", "atom"),
        ("builtin", "builtin"),
        ("keywords", "keyword"),
      ] {
      if spec.get(key) is Some(Object(words)) {
        for w, _ in words {
          styles[w] = style
        }
      }
    }
    @mode.Mode::new(
      "modelica",
      _ => State::new(indent_unit=config.indent_unit, word_styles=styles),
      has_indent=true,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  let hint = @js.JsVal::array()
  for list in [keywords_str, builtin_str, atoms_str] {
    for w in list.split(" ") {
      hint.push(@js.JsVal::from_string(w.to_owned()))
    }
  }
  @mode.register_helper("hintWords", "text/x-modelica", hint)
  @mode.define_mime("text/x-modelica", {
    name: "modelica",
    options: {
      "keywords": word_object(keywords_str),
      "builtin": word_object(builtin_str),
      "atoms": word_object(atoms_str),
      "helperType": Json::string("text/x-modelica"),
    },
  })
}

///|
fn init {
  register()
}
