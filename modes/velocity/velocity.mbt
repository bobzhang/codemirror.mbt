// Velocity templates mode (port of mode/velocity/velocity.js).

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
let keywords : Map[String, Unit] = parse_words(keywords_str)

///|
let functions : Map[String, Unit] = parse_words(functions_str)

///|
let specials : Map[String, Unit] = parse_words(specials_str)

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?:\\/|]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let unparsed_re : RegExp = RegExp::new(" *\\[ *\\[")

///|
let var_re : RegExp = RegExp::new("[\\w\\d\\$_\\.{}-]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_{}@]")

///|
let directive_re : RegExp = RegExp::new("^#@?[a-z0-9_]+ *$", flags="i")

///|
priv enum Tok {
  Base
  Str(String)
  Comment
  Unparsed
}

///|
priv struct VelocityState {
  mut tokenize : Tok
  mut before_params : Bool
  mut in_params : Bool
  mut in_string : Bool
  mut last_token_was_builtin : Bool
}

///|
fn chain(
  stream : @mode.StringStream,
  state : VelocityState,
  f : Tok,
) -> String? {
  state.tokenize = f
  run(f, stream, state)
}

///|
fn token_base(stream : @mode.StringStream, state : VelocityState) -> String? {
  let before_params = state.before_params
  state.before_params = false
  let ch = stream.next().unwrap_or("")
  if ch == "'" && !state.in_string && state.in_params {
    // start of unparsed string
    state.last_token_was_builtin = false
    chain(stream, state, Str(ch))
  } else if ch == "\"" {
    // start of parsed string
    state.last_token_was_builtin = false
    if state.in_string {
      state.in_string = false
      Some("string")
    } else if state.in_params {
      chain(stream, state, Str(ch))
    } else {
      None
    }
  } else if punc_re.matches(ch) {
    if ch == "(" && before_params {
      state.in_params = true
    } else if ch == ")" {
      state.in_params = false
      state.last_token_was_builtin = true
    }
    None
  } else if digit_re.matches(ch) {
    state.last_token_was_builtin = false
    ignore(stream.eat_while_re(number_re))
    Some("number")
  } else if ch == "#" && stream.eat("*") is Some(_) {
    // multi line comment
    state.last_token_was_builtin = false
    chain(stream, state, Comment)
  } else if ch == "#" && stream.matches(unparsed_re) {
    // unparsed content
    state.last_token_was_builtin = false
    chain(stream, state, Unparsed)
  } else if ch == "#" && stream.eat("#") is Some(_) {
    // single line comment
    state.last_token_was_builtin = false
    stream.skip_to_end()
    Some("comment")
  } else if ch == "$" {
    // variable
    ignore(stream.eat("!"))
    ignore(stream.eat_while_re(var_re))
    if specials.contains(stream.current()) {
      Some("keyword")
    } else {
      state.last_token_was_builtin = true
      state.before_params = true
      Some("builtin")
    }
  } else if operator_re.matches(ch) {
    state.last_token_was_builtin = false
    ignore(stream.eat_while_re(operator_re))
    Some("operator")
  } else {
    // get the whole word
    ignore(stream.eat_while_re(word_re))
    let word = stream.current()
    if keywords.contains(word) {
      return Some("keyword")
    }
    if functions.contains(word) ||
      (
        directive_re.matches(stream.current()) &&
        stream.peek() == Some("(") &&
        !functions.contains(@js.to_lower(word))
      ) {
      state.before_params = true
      state.last_token_was_builtin = false
      return Some("keyword")
    }
    if state.in_string {
      state.last_token_was_builtin = false
      return Some("string")
    }
    let wlen = word.length()
    if stream.pos > wlen &&
      @js.str_char_at(stream.string, stream.pos - wlen - 1) == "." &&
      state.last_token_was_builtin {
      return Some("builtin")
    }
    // default: just a "word"
    state.last_token_was_builtin = false
    None
  }
}

///|
fn run(
  tok : Tok,
  stream : @mode.StringStream,
  state : VelocityState,
) -> String? {
  match tok {
    Base => token_base(stream, state)
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        if quote == "\"" && stream.peek() == Some("$") && !escaped {
          state.in_string = true
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end {
        state.tokenize = Base
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "#" && maybe_end {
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
        if ch == "#" && maybe_end == 2 {
          state.tokenize = Base
          break
        }
        if ch == "]" {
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
impl @mode.ModeState for VelocityState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for VelocityState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("velocity", (_, _) => {
    @mode.Mode::new(
      "velocity",
      _ => {
        let st : VelocityState = {
          tokenize: Base,
          before_params: false,
          in_params: false,
          in_string: false,
          last_token_was_builtin: false,
        }
        st
      },
      block_comment_start="#*",
      block_comment_end="*#",
      line_comment="##",
      props={ "fold": Json::string("velocity") },
    )
  })
  @mode.define_mime("text/velocity", @mode.ModeSpec::new("velocity"))
}

///|
fn init {
  register()
}
