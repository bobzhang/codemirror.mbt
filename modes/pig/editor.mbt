///|
fn word_object(s : String) -> Json {
  let o : Map[String, Json] = Map([])
  for w in @js.str_split(s, " ") {
    o[w] = Json::boolean(true)
  }
  Json::object(o)
}

///|
fn spec_set(spec : @mode.ModeSpec, key : String) -> Set[String] {
  match spec.get(key) {
    Some(Object(o)) => {
      let m = Set([])
      for k, _ in o {
        m.insert(k)
      }
      m
    }
    _ => Set([])
  }
}

///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.start, _ => {
    1
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pig", (_, spec) => {
    let conf : Config = {
      keywords: spec_set(spec, "keywords"),
      builtins: spec_set(spec, "builtins"),
      types: spec_set(spec, "types"),
      multi_line_strings: spec.get_bool("multiLineStrings"),
    }
    @mode.Mode::new("pig", _ => {
      let st : State = { conf, phase: Base, }
      st
    })
  })
  @mode.define_mime("text/x-pig", {
    name: "pig",
    options: {
      "builtins": word_object(p_builtins),
      "keywords": word_object(p_keywords),
      "types": word_object(p_types),
    },
  })
  let hint = @js.JsVal::array()
  for w in @js.str_split(p_builtins + p_types + p_keywords, " ") {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "pig", hint)
}

///|
fn init {
  register()
}
