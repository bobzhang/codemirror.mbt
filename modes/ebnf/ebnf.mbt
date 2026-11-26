// EBNF mode (port of mode/ebnf/ebnf.js).

///|
using @js {type RegExp}

///|
priv enum Frame {
  Comment
  Str
  CharacterClass
}

///|
priv struct EbnfState {
  braces_mode : @mode.Mode?
  mut string_type : String?
  /// true: `/*` comment, false: `(*` comment
  mut comment_slash : Bool?
  mut braced : Int32
  lhs : Bool
  mut local_state : &@mode.ModeState?
  stack : Array[Frame]
}

///|
let string_chunk_re : RegExp = RegExp::new("^.[^\\\\\\\"\\']*")

///|
let comment_chunk_re : RegExp = RegExp::new("^.[^\\*]*")

///|
let class_chunk_re : RegExp = RegExp::new("^[^\\]\\\\]+")

///|
let directive_re : RegExp = RegExp::new("[%][A-Za-z]+")

///|
let directive_close_re : RegExp = RegExp::new("[%][}]")

///|
let slash_keyword_re : RegExp = RegExp::new("[\\/][A-Za-z]+")

///|
let escape_re : RegExp = RegExp::new("[\\][a-z]+")

///|
let dollar_num_re : RegExp = RegExp::new("[$][0-9]+")

///|
let angle_re : RegExp = RegExp::new("<<[a-zA-Z_]+>>")

///|
let ident_re : RegExp = RegExp::new("^[a-zA-Z_][a-zA-Z0-9_]*")

///|
let call_re : RegExp = RegExp::new("(?=[\\(.])")

///|
let def_re : RegExp = RegExp::new("(?=[\\s\\n]*[:=])")

///|
impl @mode.ModeState for EbnfState with fn copy(self) {
  // The local state is shared, as the original copies states shallowly.
  { ..self, stack: self.stack.copy(), }
}

///|
/// The fall-through chain of the original's `switch (peek)`, starting at the
/// case for `peek`.
fn switch_chain(stream : @mode.StringStream, peek : String) -> String?? {
  let start = match peek {
    "/" => 0
    "\\" => 1
    "." => 2
    "*" | "-" | "+" | "^" => 3
    "$" => 4
    "<" => 5
    _ => return None
  }
  if start <= 0 && stream.matches(slash_keyword_re) {
    return Some(Some("keyword"))
  }
  if start <= 1 && stream.matches(escape_re) {
    return Some(Some("string-2"))
  }
  if start <= 2 && stream.match_str(".") {
    return Some(Some("atom"))
  }
  if start <= 3 && stream.match_str(peek) {
    return Some(Some("atom"))
  }
  if start <= 4 {
    if stream.match_str("$$") {
      return Some(Some("builtin"))
    } else if stream.matches(dollar_num_re) {
      return Some(Some("variable-3"))
    }
  }
  if stream.matches(angle_re) {
    return Some(Some("builtin"))
  }
  None
}

///|
impl @mode.ModeState for EbnfState with fn token(self, stream) {
  let state = self
  if state.stack.length() == 0 {
    if stream.peek() == Some("\"") || stream.peek() == Some("'") {
      state.string_type = stream.peek()
      ignore(stream.next()) // Skip quote
      state.stack.insert(0, Str)
    } else if stream.match_str("/*") {
      state.stack.insert(0, Comment)
      state.comment_slash = Some(true)
    } else if stream.match_str("(*") {
      state.stack.insert(0, Comment)
      state.comment_slash = Some(false)
    }
  }
  match state.stack.get(0) {
    Some(Str) => {
      while state.stack.get(0) is Some(Str) && !stream.eol() {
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
      return Some(if state.lhs { "property string" } else { "string" })
    }
    Some(Comment) => {
      while state.stack.get(0) is Some(Comment) && !stream.eol() {
        if state.comment_slash == Some(true) && stream.match_str("*/") {
          ignore(state.stack.remove(0))
          state.comment_slash = None
        } else if state.comment_slash == Some(false) && stream.match_str("*)") {
          ignore(state.stack.remove(0))
          state.comment_slash = None
        } else {
          ignore(stream.match_re(comment_chunk_re))
        }
      }
      return Some("comment")
    }
    Some(CharacterClass) => {
      while state.stack.get(0) is Some(CharacterClass) && !stream.eol() {
        if !(stream.matches(class_chunk_re) || stream.match_str(".")) {
          ignore(state.stack.remove(0))
        }
      }
      return Some("operator")
    }
    None => ()
  }
  let peek = stream.peek().unwrap_or("")
  match state.braces_mode {
    Some(bm) if state.braced != 0 || peek == "{" => {
      let ls = match state.local_state {
        Some(ls) => ls
        None => {
          let ls = @mode.start_state(bm)
          state.local_state = Some(ls)
          ls
        }
      }
      let mut token = ls.token(stream)
      let text = stream.current()
      if token is None || token == Some("") {
        for c in text {
          if c == '{' {
            if state.braced == 0 {
              token = Some("matchingbracket")
            }
            state.braced += 1
          } else if c == '}' {
            state.braced -= 1
            if state.braced == 0 {
              token = Some("matchingbracket")
            }
          }
        }
      }
      return token
    }
    _ => ()
  }
  match peek {
    "[" => {
      ignore(stream.next())
      state.stack.insert(0, CharacterClass)
      return Some("bracket")
    }
    ":" | "|" | ";" => {
      ignore(stream.next())
      return Some("operator")
    }
    "%" =>
      if stream.match_str("%%") {
        return Some("header")
      } else if stream.matches(directive_re) {
        return Some("keyword")
      } else if stream.matches(directive_close_re) {
        return Some("matchingbracket")
      }
    _ =>
      match switch_chain(stream, peek) {
        Some(style) => return style
        None => ()
      }
  }
  if stream.match_str("//") {
    stream.skip_to_end()
    Some("comment")
  } else if stream.match_str("return") {
    Some("operator")
  } else if stream.matches(ident_re) {
    if stream.matches(call_re) {
      return Some("variable")
    } else if stream.matches(def_re) {
      return Some("def")
    }
    Some("variable-2")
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
  @mode.define_mode("ebnf", (config, _) => {
    let braces_mode = match config.extra.get("bracesMode") {
      Some(Null) | None => None
      Some(j) => Some(@mode.get_mode(config, @mode.ModeSpec::from_json(j)))
    }
    @mode.Mode::new("ebnf", _ => {
      let st : EbnfState = {
        braces_mode,
        string_type: None,
        comment_slash: None,
        braced: 0,
        lhs: true,
        local_state: None,
        stack: [],
      }
      st
    })
  })
  @mode.define_mime("text/x-ebnf", @mode.ModeSpec::new("ebnf"))
}

///|
fn init {
  register()
}
