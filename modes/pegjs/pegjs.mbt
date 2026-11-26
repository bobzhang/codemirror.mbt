// PEG.js grammar mode (port of mode/pegjs/pegjs.js).

///|
using @js {type RegExp}

///|
let identifier_re : RegExp = RegExp::new("^[a-zA-Z_][a-zA-Z0-9_]*")

///|
let string_chunk_re : RegExp = RegExp::new("^.[^\\\\\\\"\\']*")

///|
let comment_chunk_re : RegExp = RegExp::new("^.[^\\*]*")

///|
let class_chunk_re : RegExp = RegExp::new("^[^\\]\\\\]+")

///|
let class_escape_re : RegExp = RegExp::new("^\\\\.")

///|
priv struct PegState {
  js_mode : @mode.Mode
  mut in_string : Bool
  mut string_type : String?
  mut in_comment : Bool
  mut in_character_class : Bool
  mut braced : Int32
  lhs : Bool
  /// Shared between copies of the state, as in the original (which copies
  /// it shallowly).
  mut local_state : &@mode.ModeState?
}

///|
impl @mode.ModeState for PegState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PegState with fn token(self, stream) {
  let state = self
  //check for state changes
  if !state.in_string &&
    !state.in_comment &&
    (stream.peek() == Some("\"") || stream.peek() == Some("'")) {
    state.string_type = stream.peek()
    ignore(stream.next()) // Skip quote
    state.in_string = true // Update state
  }
  if !state.in_string && !state.in_comment && stream.match_str("/*") {
    state.in_comment = true
  }
  if state.in_string {
    while state.in_string && !stream.eol() {
      if stream.peek() == state.string_type {
        ignore(stream.next()) // Skip quote
        state.in_string = false // Clear flag
      } else if stream.peek() == Some("\\") {
        ignore(stream.next())
        ignore(stream.next())
      } else {
        ignore(stream.match_re(string_chunk_re))
      }
    }
    Some(if state.lhs { "property string" } else { "string" })
  } else if state.in_comment {
    while state.in_comment && !stream.eol() {
      if stream.match_str("*/") {
        state.in_comment = false // Clear flag
      } else {
        ignore(stream.match_re(comment_chunk_re))
      }
    }
    Some("comment")
  } else if state.in_character_class {
    while state.in_character_class && !stream.eol() {
      if !(stream.matches(class_chunk_re) || stream.matches(class_escape_re)) {
        state.in_character_class = false
      }
    }
    None
  } else if stream.peek() == Some("[") {
    ignore(stream.next())
    state.in_character_class = true
    Some("bracket")
  } else if stream.match_str("//") {
    stream.skip_to_end()
    Some("comment")
  } else if state.braced != 0 || stream.peek() == Some("{") {
    let ls = match state.local_state {
      Some(ls) => ls
      None => {
        let ls = @mode.start_state(state.js_mode)
        state.local_state = Some(ls)
        ls
      }
    }
    let token = ls.token(stream)
    let text = stream.current()
    if token is None || token == Some("") {
      for c in text {
        if c == '{' {
          state.braced += 1
        } else if c == '}' {
          state.braced -= 1
        }
      }
    }
    token
  } else if stream.matches(identifier_re) {
    if stream.peek() == Some(":") {
      Some("variable")
    } else {
      Some("variable-2")
    }
  } else if stream.peek() is Some("[" | "]" | "(" | ")") {
    ignore(stream.next())
    Some("bracket")
  } else {
    if !stream.eat_space() {
      ignore(stream.next())
    }
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pegjs", (config, _) => {
    let js_mode = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
    @mode.Mode::new("pegjs", _ => {
      let st : PegState = {
        js_mode,
        in_string: false,
        string_type: None,
        in_comment: false,
        in_character_class: false,
        braced: 0,
        lhs: true,
        local_state: None,
      }
      st
    })
  })
}

///|
fn init {
  register()
}
