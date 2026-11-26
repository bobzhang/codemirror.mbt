// Spreadsheet formula mode (port of mode/spreadsheet/spreadsheet.js).

///|
using @js {type RegExp}

///|
let string_chunk_re : RegExp = RegExp::new("^.[^\\\\\\\"\\']*")

///|
let class_chunk_re : RegExp = RegExp::new("^[^\\]\\\\]+")

///|
let class_escape_re : RegExp = RegExp::new("^\\\\.")

///|
let escape_word_re : RegExp = RegExp::new("\\\\[a-z]+")

///|
let digits_re : RegExp = RegExp::new("\\d+")

///|
let word_tail_re : RegExp = RegExp::new("^\\w+")

///|
let ident_re : RegExp = RegExp::new("^[a-zA-Z_]\\w*")

///|
let call_re : RegExp = RegExp::new("(?=[\\(.])")

///|
priv struct SheetState {
  mut string_type : String?
  stack : Array[String]
}

///|
impl @mode.ModeState for SheetState with fn copy(self) {
  { ..self, stack: self.stack.copy(), }
}

///|
impl @mode.ModeState for SheetState with fn token(self, stream) {
  let state = self
  //check for state changes
  if state.stack.length() == 0 {
    //strings
    if stream.peek() == Some("\"") || stream.peek() == Some("'") {
      state.string_type = stream.peek()
      ignore(stream.next()) // Skip quote
      state.stack.insert(0, "string")
    }
  }
  match state.stack.get(0) {
    Some("string") => {
      while state.stack.get(0) == Some("string") && !stream.eol() {
        if stream.peek() == state.string_type {
          ignore(stream.next()) // Skip quote
          ignore(state.stack.remove(0)) // Clear flag
        } else if stream.peek() == Some("\\") {
          ignore(stream.next())
          ignore(stream.next())
        } else {
          ignore(stream.match_re(string_chunk_re))
        }
      }
      return Some("string")
    }
    Some("characterClass") => {
      while state.stack.get(0) == Some("characterClass") && !stream.eol() {
        if !(stream.matches(class_chunk_re) || stream.matches(class_escape_re)) {
          ignore(state.stack.remove(0))
        }
      }
      return Some("operator")
    }
    _ => ()
  }
  let peek = stream.peek()
  match peek {
    Some("[") => {
      ignore(stream.next())
      state.stack.insert(0, "characterClass")
      return Some("bracket")
    }
    Some(":") => {
      ignore(stream.next())
      return Some("operator")
    }
    Some("\\") =>
      if stream.matches(escape_word_re) {
        return Some("string-2")
      } else {
        ignore(stream.next())
        return Some("atom")
      }
    Some("." | "," | ";" | "*" | "-" | "+" | "^" | "<" | "/" | "=") => {
      ignore(stream.next())
      return Some("atom")
    }
    Some("$") => {
      ignore(stream.next())
      return Some("builtin")
    }
    _ => ()
  }
  if stream.matches(digits_re) {
    if stream.matches(word_tail_re) {
      return Some("error")
    }
    Some("number")
  } else if stream.matches(ident_re) {
    if stream.matches(call_re, consume=false) {
      return Some("keyword")
    }
    Some("variable-2")
  } else if peek is Some("[" | "]" | "(" | ")" | "{" | "}") {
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
  @mode.define_mode("spreadsheet", (_, _) => {
    @mode.Mode::new("spreadsheet", _ => {
      let st : SheetState = { string_type: None, stack: [], }
      st
    })
  })
  @mode.define_mime("text/x-spreadsheet", @mode.ModeSpec::new("spreadsheet"))
}

///|
fn init {
  register()
}
