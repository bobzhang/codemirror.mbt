// Haskell mode (port of mode/haskell/haskell.js).

///|
using @js {type RegExp}

///|
let small_re : RegExp = RegExp::new("[a-z_]")

///|
let large_re : RegExp = RegExp::new("[A-Z]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let hexit_re : RegExp = RegExp::new("[0-9A-Fa-f]")

///|
let octit_re : RegExp = RegExp::new("[0-7]")

///|
let id_re : RegExp = RegExp::new("[a-z_A-Z0-9'\\xa1-\\uffff]")

///|
let symbol_re : RegExp = RegExp::new("[-!#$%&*+.\\/<=>?@\\\\^|~:]")

///|
let special_re : RegExp = RegExp::new("[(),;[\\]`{}]")

///|
let white_char_re : RegExp = RegExp::new("[ \\t\\v\\f]")

///|
let x_re : RegExp = RegExp::new("[xX]")

///|
let o_re : RegExp = RegExp::new("[oO]")

///|
let frac_re : RegExp = RegExp::new("^\\.\\d+")

///|
let e_re : RegExp = RegExp::new("[eE]")

///|
let sign_re : RegExp = RegExp::new("[-+]")

///|
let dash_re : RegExp = RegExp::new("-")

///|
priv enum F {
  Normal
  NComment(String, Int32)
  StringLiteral
  StringGap
}

///|
priv struct HaskellState {
  words : Map[String, String]
  mut f : F
}

///|
fn switch_state(
  source : @mode.StringStream,
  state : HaskellState,
  f : F,
) -> String? {
  state.f = f
  run(f, source, state)
}

///|
fn normal(source : @mode.StringStream, state : HaskellState) -> String? {
  if source.eat_while_re(white_char_re) {
    return None
  }
  let ch = source.next().unwrap_or("")
  if special_re.matches(ch) {
    if ch == "{" && source.eat("-") is Some(_) {
      let t = if source.eat("#") is Some(_) { "meta" } else { "comment" }
      return switch_state(source, state, NComment(t, 1))
    }
    return None
  }
  if ch == "'" {
    if source.eat("\\") is Some(_) {
      ignore(source.next()) // should handle other escapes here
    } else {
      ignore(source.next())
    }
    if source.eat("'") is Some(_) {
      return Some("string")
    }
    return Some("string error")
  }
  if ch == "\"" {
    return switch_state(source, state, StringLiteral)
  }
  if large_re.matches(ch) {
    ignore(source.eat_while_re(id_re))
    if source.eat(".") is Some(_) {
      return Some("qualifier")
    }
    return Some("variable-2")
  }
  if small_re.matches(ch) {
    ignore(source.eat_while_re(id_re))
    return Some("variable")
  }
  if digit_re.matches(ch) {
    if ch == "0" {
      if source.eat_re(x_re) is Some(_) {
        ignore(source.eat_while_re(hexit_re)) // should require at least 1
        return Some("integer")
      }
      if source.eat_re(o_re) is Some(_) {
        ignore(source.eat_while_re(octit_re)) // should require at least 1
        return Some("number")
      }
    }
    ignore(source.eat_while_re(digit_re))
    ignore(source.match_re(frac_re))
    if source.eat_re(e_re) is Some(_) {
      ignore(source.eat_re(sign_re))
      ignore(source.eat_while_re(digit_re)) // should require at least 1
    }
    return Some("number")
  }
  if ch == "." && source.eat(".") is Some(_) {
    return Some("keyword")
  }
  if symbol_re.matches(ch) {
    if ch == "-" && source.eat_re(dash_re) is Some(_) {
      ignore(source.eat_while_re(dash_re))
      if source.eat_re(symbol_re) is None {
        source.skip_to_end()
        return Some("comment")
      }
    }
    let t = if ch == ":" { "variable-2" } else { "variable" }
    ignore(source.eat_while_re(symbol_re))
    return Some(t)
  }
  Some("error")
}

///|
fn run(f : F, source : @mode.StringStream, state : HaskellState) -> String? {
  match f {
    Normal => normal(source, state)
    NComment(type_, nest) => {
      let mut curr_nest = nest
      while !source.eol() {
        let ch = source.next()
        if ch == Some("{") && source.eat("-") is Some(_) {
          curr_nest += 1
        } else if ch == Some("-") && source.eat("}") is Some(_) {
          curr_nest -= 1
          if curr_nest == 0 {
            state.f = Normal
            return Some(type_)
          }
        }
      }
      state.f = if curr_nest == 0 { Normal } else { NComment(type_, curr_nest) }
      Some(type_)
    }
    StringLiteral => {
      while !source.eol() {
        let ch = source.next()
        if ch == Some("\"") {
          state.f = Normal
          return Some("string")
        }
        if ch == Some("\\") {
          if source.eol() || source.eat_re(white_char_re) is Some(_) {
            state.f = StringGap
            return Some("string")
          }
          if source.eat("&") is None {
            ignore(source.next()) // should handle other escapes here
          }
        }
      }
      state.f = Normal
      Some("string error")
    }
    StringGap => {
      if source.eat("\\") is Some(_) {
        return switch_state(source, state, StringLiteral)
      }
      ignore(source.next())
      state.f = Normal
      Some("error")
    }
  }
}

///|
impl @mode.ModeState for HaskellState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for HaskellState with fn token(self, stream) {
  let t = run(self.f, stream, self)
  match self.words.get(stream.current()) {
    Some(w) => Some(w)
    None => t
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("haskell", (_, spec) => {
    let words = well_known_words.copy()
    match spec.get("overrideKeywords") {
      Some(Object(o)) =>
        for k, v in o {
          if v is String(s) {
            words[k] = s
          }
        }
      _ => ()
    }
    @mode.Mode::new(
      "haskell",
      _ => {
        let st : HaskellState = { words, f: Normal, }
        st
      },
      block_comment_start="{-",
      block_comment_end="-}",
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-haskell", @mode.ModeSpec::new("haskell"))
}

///|
fn init {
  register()
}
