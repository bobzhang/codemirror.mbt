// Elm mode (port of mode/elm/elm.js).

///|
using @js {type RegExp}

///|
let lower_re : RegExp = RegExp::new("[a-z]")

///|
let upper_re : RegExp = RegExp::new("[A-Z]")

///|
let inner_re : RegExp = RegExp::new("[a-zA-Z0-9_]")

///|
let digit_re : RegExp = RegExp::new("[0-9]")

///|
let hex_re : RegExp = RegExp::new("[0-9A-Fa-f]")

///|
let symbol_re : RegExp = RegExp::new("[-&*+.\\\\/<>=?^|:]")

///|
let special_re : RegExp = RegExp::new("[(),[\\]{}]")

///|
let spaces_re : RegExp = RegExp::new("[ \\v\\f]")

///|
let x_re : RegExp = RegExp::new("[xX]")

///|
let e_re : RegExp = RegExp::new("[eE]")

///|
let sign_re : RegExp = RegExp::new("[-+]")

///|
let well_known_words : Array[String] = [
  "case", "of", "as", "if", "then", "else", "let", "in", "type", "alias", "module",
  "where", "import", "exposing", "port",
]

///|
priv enum F {
  Normal
  /// The nesting depth is shared between copies, like the original's
  /// closure variable.
  MultiComment(Ref[Int32])
  MultiString
  SingleString
  Char
  Glsl
}

///|
priv struct ElmState {
  mut f : F
}

///|
fn switch_state(
  source : @mode.StringStream,
  state : ElmState,
  f : F,
) -> String? {
  state.f = f
  run(f, source, state)
}

///|
fn multi_comment(nest : Int32) -> F {
  if nest == 0 {
    Normal
  } else {
    MultiComment({ val: nest, })
  }
}

///|
fn chomp_until(
  source : @mode.StringStream,
  state : ElmState,
  escaped : String,
  close : String,
) -> String? {
  while source.skip_to(escaped) {
    ignore(source.next())
    ignore(source.next())
  }
  if source.skip_to(close) {
    ignore(source.next())
    state.f = Normal
    return Some("string")
  }
  source.skip_to_end()
  state.f = Normal
  Some("error")
}

///|
fn normal(source : @mode.StringStream, state : ElmState) -> String? {
  if source.eat_while_re(spaces_re) {
    return None
  }
  let ch = source.next().unwrap_or("")
  if special_re.matches(ch) {
    return if ch == "{" && source.eat("-") is Some(_) {
      switch_state(source, state, multi_comment(1))
    } else if ch == "[" && source.match_str("glsl|") {
      switch_state(source, state, Glsl)
    } else {
      Some("builtin")
    }
  }
  if ch == "'" {
    return switch_state(source, state, Char)
  }
  if ch == "\"" {
    return if source.eat("\"") is Some(_) {
      if source.eat("\"") is Some(_) {
        switch_state(source, state, MultiString)
      } else {
        Some("string")
      }
    } else {
      switch_state(source, state, SingleString)
    }
  }
  if upper_re.matches(ch) {
    ignore(source.eat_while_re(inner_re))
    return Some("variable-2")
  }
  if lower_re.matches(ch) {
    let is_def = source.pos == 1
    ignore(source.eat_while_re(inner_re))
    return Some(if is_def { "def" } else { "variable" })
  }
  if digit_re.matches(ch) {
    if ch == "0" {
      if source.eat_re(x_re) is Some(_) {
        ignore(source.eat_while_re(hex_re)) // should require at least 1
        return Some("number")
      }
    } else {
      ignore(source.eat_while_re(digit_re))
    }
    if source.eat(".") is Some(_) {
      ignore(source.eat_while_re(digit_re)) // should require at least 1
    }
    if source.eat_re(e_re) is Some(_) {
      ignore(source.eat_re(sign_re))
      ignore(source.eat_while_re(digit_re)) // should require at least 1
    }
    return Some("number")
  }
  if symbol_re.matches(ch) {
    if ch == "-" && source.eat("-") is Some(_) {
      source.skip_to_end()
      return Some("comment")
    }
    ignore(source.eat_while_re(symbol_re))
    return Some("keyword")
  }
  if ch == "_" {
    return Some("keyword")
  }
  Some("error")
}

///|
fn run(f : F, source : @mode.StringStream, state : ElmState) -> String? {
  match f {
    Normal => normal(source, state)
    MultiComment(nest) => {
      while !source.eol() {
        let ch = source.next()
        if ch == Some("{") && source.eat("-") is Some(_) {
          nest.val += 1
        } else if ch == Some("-") && source.eat("}") is Some(_) {
          nest.val -= 1
          if nest.val == 0 {
            state.f = Normal
            return Some("comment")
          }
        }
      }
      state.f = multi_comment(nest.val)
      Some("comment")
    }
    MultiString => {
      while !source.eol() {
        let ch = source.next()
        if ch == Some("\"") &&
          source.eat("\"") is Some(_) &&
          source.eat("\"") is Some(_) {
          state.f = Normal
          return Some("string")
        }
      }
      Some("string")
    }
    SingleString => chomp_until(source, state, "\\\"", "\"")
    Char => chomp_until(source, state, "\\'", "'")
    Glsl => {
      while !source.eol() {
        let ch = source.next()
        if ch == Some("|") && source.eat("]") is Some(_) {
          state.f = Normal
          return Some("string")
        }
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for ElmState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for ElmState with fn token(self, stream) {
  let t = run(self.f, stream, self)
  if well_known_words.contains(stream.current()) {
    Some("keyword")
  } else {
    t
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("elm", (_, _) => {
    @mode.Mode::new(
      "elm",
      _ => {
        let st : ElmState = { f: Normal, }
        st
      },
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-elm", @mode.ModeSpec::new("elm"))
}

///|
fn init {
  register()
}
