// Mathematica mode (port of mode/mathematica/mathematica.js).

///|
let literal_styles : Array[String] = [
  "atom", "meta", "string-2", "variable-2", "variable-2", "variable-2", "variable-2",
  "variable-3", "bracket", "variable-2",
]

///|
priv enum Tok {
  Base
  Str
  Comment
}

///|
priv struct MmaState {
  mut tokenize : Tok
  mut comment_level : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : MmaState) -> String? {
  let ch = stream.next()
  // string
  if ch == Some("\"") {
    state.tokenize = Str
    return token_string(stream, state)
  }
  // comment
  if ch == Some("(") {
    if stream.eat("*") is Some(_) {
      state.comment_level += 1
      state.tokenize = Comment
      return token_comment(stream, state)
    }
  }
  // go back one character
  stream.back_up(1)
  // look for numbers
  if stream.matches(re_base_form) || stream.matches(re_float_form) {
    return Some("number")
  }
  for i, style in literal_styles {
    if stream.matches(literal_res[i]) {
      return Some(style)
    }
  }
  // Literals like variables, keywords, functions
  if stream.matches(re_id_in_context) {
    return Some("keyword")
  }
  // operators
  if stream.matches(literal_res[literal_styles.length()]) {
    return Some("operator")
  }
  // everything else is an error
  ignore(stream.next())
  Some("error")
}

///|
fn token_string(stream : @mode.StringStream, state : MmaState) -> String? {
  let mut end = false
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == "\"" && !escaped {
      end = true
      break
    }
    escaped = !escaped && next == "\\"
  }
  if end && !escaped {
    state.tokenize = Base
  }
  Some("string")
}

///|
fn token_comment(stream : @mode.StringStream, state : MmaState) -> String? {
  let mut prev = None
  while state.comment_level > 0 {
    guard stream.next() is Some(next) else { break }
    if prev == Some("(") && next == "*" {
      state.comment_level += 1
    }
    if prev == Some("*") && next == ")" {
      state.comment_level -= 1
    }
    prev = Some(next)
  }
  if state.comment_level <= 0 {
    state.tokenize = Base
  }
  Some("comment")
}

///|
impl @mode.ModeState for MmaState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MmaState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  match self.tokenize {
    Base => token_base(stream, self)
    Str => token_string(stream, self)
    Comment => token_comment(stream, self)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mathematica", (_, _) => {
    @mode.Mode::new(
      "mathematica",
      _ => {
        let st : MmaState = { tokenize: Base, comment_level: 0, }
        st
      },
      block_comment_start="(*",
      block_comment_end="*)",
    )
  })
  @mode.define_mime("text/x-mathematica", @mode.ModeSpec::new("mathematica"))
}

///|
fn init {
  register()
}
