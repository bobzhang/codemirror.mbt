// CMake mode (port of mode/cmake/cmake.js).

///|
using @js {type RegExp}

///|
let variable_regex : RegExp = RegExp::new("^({)?[a-zA-Z0-9_]+(})?")

///|
let def_re : RegExp = RegExp::new("^(\\s+)?\\w+\\(")

///|
let def_space_re : RegExp = RegExp::new("^(\\s+)?\\w+\\ \\(")

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let word_dash_re : RegExp = RegExp::new("[\\w-]")

///|
priv struct CmakeState {
  mut continue_string : Bool
  /// The open quote, if any (false in the original).
  mut pending : String?
}

///|
fn token_string(stream : @mode.StringStream, state : CmakeState) -> String? {
  let mut current = None
  let mut prev = None
  let mut found_var = false
  while !stream.eol() {
    current = stream.next()
    if current == state.pending {
      break
    }
    if current == Some("$") && prev != Some("\\") && state.pending == Some("\"") {
      found_var = true
      break
    }
    prev = current
  }
  if found_var {
    stream.back_up(1)
  }
  state.continue_string = !(current is Some(_) && current == state.pending)
  Some("string")
}

///|
fn tokenize(stream : @mode.StringStream, state : CmakeState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "$" {
    if stream.matches(variable_regex) {
      return Some("variable-2")
    }
    return Some("variable")
  }
  if state.continue_string {
    stream.back_up(1)
    return token_string(stream, state)
  }
  if stream.matches(def_re) || stream.matches(def_space_re) {
    stream.back_up(1)
    return Some("def")
  }
  if ch == "#" {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "'" || ch == "\"" {
    state.pending = Some(ch)
    return token_string(stream, state)
  }
  if ch == "(" || ch == ")" {
    return Some("bracket")
  }
  if digit_re.matches(ch) {
    return Some("number")
  }
  ignore(stream.eat_while_re(word_dash_re))
  None
}

///|
impl @mode.ModeState for CmakeState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CmakeState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  tokenize(stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cmake", (_, _) => {
    @mode.Mode::new("cmake", _ => {
      let st : CmakeState = { continue_string: false, pending: None, }
      st
    })
  })
  @mode.define_mime("text/x-cmake", @mode.ModeSpec::new("cmake"))
}

///|
fn init {
  register()
}
