// Fortran mode (port of mode/fortran/fortran.js).

///|
using @js {type RegExp}

///|
let operator_re : RegExp = RegExp::new("[+\\-*&=<>\\/\\:]")

///|
let lit_operator : RegExp = RegExp::new(
  "^\\.(and|or|eq|lt|le|gt|ge|ne|not|eqv|neqv)\\.",
  flags="i",
)

///|
let punc_re : RegExp = RegExp::new("[\\[\\]\\(\\),]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv struct FortranState {
  mut string_quote : String?
}

///|
fn token_base(stream : @mode.StringStream, state : FortranState) -> String? {
  if stream.matches(lit_operator) {
    return Some("operator")
  }
  let ch = stream.next().unwrap_or("")
  if ch == "!" {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "\"" || ch == "'" {
    state.string_quote = Some(ch)
    return token_string(ch, stream, state)
  }
  if punc_re.matches(ch) {
    return None
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let word = @js.to_lower(stream.current())
  if keywords.contains(word) {
    return Some("keyword")
  }
  if builtins.contains(word) || data_types.contains(word) {
    return Some("builtin")
  }
  Some("variable")
}

///|
fn token_string(
  quote : String,
  stream : @mode.StringStream,
  state : FortranState,
) -> String? {
  let mut escaped = false
  let mut end = false
  while stream.next() is Some(next) {
    if next == quote && !escaped {
      end = true
      break
    }
    escaped = !escaped && next == "\\"
  }
  if end || !escaped {
    state.string_quote = None
  }
  Some("string")
}

///|
impl @mode.ModeState for FortranState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for FortranState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  match self.string_quote {
    Some(q) => token_string(q, stream, self)
    None => token_base(stream, self)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("fortran", (_, _) => {
    @mode.Mode::new("fortran", _ => {
      let st : FortranState = { string_quote: None, }
      st
    })
  })
  @mode.define_mime("text/x-fortran", @mode.ModeSpec::new("fortran"))
}

///|
fn init {
  register()
}
