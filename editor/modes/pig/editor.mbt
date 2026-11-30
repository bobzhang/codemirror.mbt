///|
fn word_object(s : String) -> Json {
  let o : Map[String, Json] = Map([])
  for w in @js.str_split(s, " ") {
    o[w] = Json::boolean(true)
  }
  Json::object(o)
}

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> Array[String] {
  match spec.get(key) {
    Some(Object(o)) => o.keys().collect()
    _ => []
  }
}

///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pig", (_, spec) => {
    let initial = State::new(
      keywords=spec_words(spec, "keywords"),
      builtins=spec_words(spec, "builtins"),
      types=spec_words(spec, "types"),
      multi_line_strings=spec.get_bool("multiLineStrings"),
    )
    @mode.Mode::new("pig", _ => Editor::{ state: initial.copy(), })
  })
  @mode.define_mime("text/x-pig", {
    name: "pig",
    options: {
      "builtins": word_object(@shared.builtins_text),
      "keywords": word_object(@shared.keywords_text),
      "types": word_object(@shared.types_text),
    },
  })
  let hint = @js.JsVal::array()
  for
    w in @js.str_split(
      @shared.builtins_text + @shared.types_text + @shared.keywords_text,
      " ",
    ) {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "pig", hint)
}

///|
fn init {
  register()
}
