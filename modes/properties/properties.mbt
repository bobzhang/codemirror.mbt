// Properties / INI mode (port of mode/properties/properties.js).

///|
priv struct PropState {
  /// "def", "quote" or "comment"
  mut position : String
  mut next_multiline : Bool
  mut in_multiline : Bool
  mut after_section : Bool
}

///|
impl @mode.ModeState for PropState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PropState with fn token(self, stream) {
  let state = self
  let sol = stream.sol() || state.after_section
  let eol = stream.eol()
  state.after_section = false
  if sol {
    if state.next_multiline {
      state.in_multiline = true
      state.next_multiline = false
    } else {
      state.position = "def"
    }
  }
  if eol && !state.next_multiline {
    state.in_multiline = false
    state.position = "def"
  }
  if sol {
    while stream.eat_space() {

    }
  }
  let ch = stream.next().unwrap_or("")
  if sol && (ch == "#" || ch == "!" || ch == ";") {
    state.position = "comment"
    stream.skip_to_end()
    return Some("comment")
  } else if sol && ch == "[" {
    state.after_section = true
    ignore(stream.skip_to("]"))
    ignore(stream.eat("]"))
    return Some("header")
  } else if ch == "=" || ch == ":" {
    state.position = "quote"
    return None
  } else if ch == "\\" && state.position == "quote" {
    if stream.eol() {
      // Multiline value
      state.next_multiline = true
    }
  }
  Some(state.position)
}

///|
impl @mode.ModeState for PropState with fn get(self, key) {
  match key {
    "position" => Json::string(self.position)
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("properties", (_, _) => {
    @mode.Mode::new("properties", _ => {
      let st : PropState = {
        position: "def",
        next_multiline: false,
        in_multiline: false,
        after_section: false,
      }
      st
    })
  })
  @mode.define_mime("text/x-properties", @mode.ModeSpec::new("properties"))
  @mode.define_mime("text/x-ini", @mode.ModeSpec::new("properties"))
}

///|
fn init {
  register()
}
