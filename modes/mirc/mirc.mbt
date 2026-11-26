// mIRC scripting mode (port of mode/mirc/mirc.js).

///|
using @js {type RegExp}

///|
fn parse_words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let specials : Map[String, Unit] = parse_words(specials_str)

///|
let keywords : Map[String, Unit] = parse_words(keywords_str)

///|
let functions : Map[String, Unit] = parse_words(functions_str)

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?^\\/\\|]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let any_re : RegExp = RegExp::new(".")

///|
let unparsed_re : RegExp = RegExp::new(" *\\( *\\(")

///|
let dq_re : RegExp = RegExp::new("\"")

///|
let ident_dollar_re : RegExp = RegExp::new("[$_a-z0-9A-Z\\.:]")

///|
let percent_re : RegExp = RegExp::new("[^,\\s()]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_{}]")

///|
priv enum Tok {
  Base
  Comment
  Unparsed
}

///|
priv struct MircState {
  mut tokenize : Tok
  mut before_params : Bool
  mut in_params : Bool
}

///|
fn chain(stream : @mode.StringStream, state : MircState, f : Tok) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : MircState) -> String? {
  let before_params = state.before_params
  state.before_params = false
  let ch = stream.next().unwrap_or("")
  if punc_re.matches(ch) {
    if ch == "(" && before_params {
      state.in_params = true
    } else if ch == ")" {
      state.in_params = false
    }
    None
  } else if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    Some("number")
  } else if ch == "\\" {
    ignore(stream.eat("\\"))
    ignore(stream.eat_re(any_re))
    Some("number")
  } else if ch == "/" && stream.eat("*") is Some(_) {
    chain(stream, state, Comment)
  } else if ch == ";" && stream.matches(unparsed_re) {
    chain(stream, state, Unparsed)
  } else if ch == ";" && !state.in_params {
    stream.skip_to_end()
    Some("comment")
  } else if ch == "\"" {
    ignore(stream.eat_re(dq_re))
    Some("keyword")
  } else if ch == "$" {
    ignore(stream.eat_while_re(ident_dollar_re))
    if specials.contains(@js.to_lower(stream.current())) {
      Some("keyword")
    } else {
      state.before_params = true
      Some("builtin")
    }
  } else if ch == "%" {
    ignore(stream.eat_while_re(percent_re))
    state.before_params = true
    Some("string")
  } else if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    Some("operator")
  } else {
    ignore(stream.eat_while_re(word_re))
    let word = @js.to_lower(stream.current())
    if keywords.contains(word) {
      return Some("keyword")
    }
    if functions.contains(word) {
      state.before_params = true
      return Some("keyword")
    }
    None
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : MircState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
    Unparsed => {
      let mut maybe_end = 0
      while stream.next() is Some(ch) {
        if ch == ";" && maybe_end == 2 {
          state.tokenize = Base
          break
        }
        if ch == ")" {
          maybe_end += 1
        } else if ch != " " {
          maybe_end = 0
        }
      }
      Some("meta")
    }
  }
}

///|
impl @mode.ModeState for MircState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MircState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/mirc", @mode.ModeSpec::new("mirc"))
  @mode.define_mode("mirc", (_, _) => {
    @mode.Mode::new("mirc", _ => {
      let st : MircState = {
        tokenize: Base,
        before_params: false,
        in_params: false,
      }
      st
    })
  })
}

///|
fn init {
  register()
}
