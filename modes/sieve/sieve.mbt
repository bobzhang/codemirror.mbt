// Sieve mail filter mode (port of mode/sieve/sieve.js).

///|
using @js {type RegExp}

///|
let keywords : Array[String] = ["if", "elsif", "else", "stop", "require"]

///|
let atoms : Array[String] = ["true", "false", "not"]

///|
let punc_re : RegExp = RegExp::new("[{}\\(\\),;]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let digits_re : RegExp = RegExp::new("[\\d]")

///|
let unit_re : RegExp = RegExp::new("[KkMmGg]")

///|
let tag_start_re : RegExp = RegExp::new("[a-zA-Z_]")

///|
let tag_re : RegExp = RegExp::new("[a-zA-Z0-9_]")

///|
let word_re : RegExp = RegExp::new("\\w")

///|
priv enum Tok {
  Base
  CComment
  Str(String)
  MultiLineString
}

///|
priv struct SieveState {
  indent_unit : Int32
  mut tokenize : Tok
  base_indent : Int32
  indent : Array[String]
}

///|
fn token_base(stream : @mode.StringStream, state : SieveState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "/" && stream.eat("*") is Some(_) {
    state.tokenize = CComment
    return run(CComment, stream, state)
  }
  if ch == "#" {
    stream.skip_to_end()
    return Some("comment")
  }
  if ch == "\"" {
    state.tokenize = Str(ch)
    return run(Str(ch), stream, state)
  }
  if ch == "(" {
    state.indent.push("(")
    // add virtual angel wings so that editor behaves more sane in case of
    // broken brackets
    state.indent.push("{")
    return None
  }
  if ch == "{" {
    state.indent.push("{")
    return None
  }
  if ch == ")" {
    ignore(state.indent.pop())
    ignore(state.indent.pop())
  }
  if ch == "}" {
    ignore(state.indent.pop())
    return None
  }
  if punc_re.matches(ch) {
    return None
  }
  // 1*DIGIT "K" / "M" / "G"
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(digits_re))
    ignore(stream.eat_re(unit_re))
    return Some("number")
  }
  // ":" (ALPHA / "_") *(ALPHA / DIGIT / "_")
  if ch == ":" {
    ignore(stream.eat_while_re(tag_start_re))
    ignore(stream.eat_while_re(tag_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  if cur == "text" && stream.eat(":") is Some(_) {
    state.tokenize = MultiLineString
    return Some("string")
  }
  if keywords.contains(cur) {
    return Some("keyword")
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : SieveState) -> String? {
  match tok {
    Base => token_base(stream, state)
    MultiLineString => {
      // the first line is special it may contain a comment
      if !stream.sol() {
        ignore(stream.eat_space())
        if stream.peek() == Some("#") {
          stream.skip_to_end()
          return Some("comment")
        }
        stream.skip_to_end()
        return Some("string")
      }
      if stream.next() == Some(".") && stream.eol() {
        state.tokenize = Base
      }
      Some("string")
    }
    CComment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if maybe_end && ch == "/" {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
    Str(quote) => {
      let mut escaped = false
      while stream.next() is Some(ch) {
        if ch == quote && !escaped {
          break
        }
        escaped = !escaped && ch == "\\"
      }
      if !escaped {
        state.tokenize = Base
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for SieveState with fn copy(self) {
  { ..self, indent: self.indent.copy(), }
}

///|
impl @mode.ModeState for SieveState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
impl @mode.ModeState for SieveState with fn indent(self, text_after, _line) {
  let mut length = self.indent.length()
  if @js.str_char_at(text_after, 0) == "}" {
    length -= 1
  }
  if length < 0 {
    length = 0
  }
  Some(length * self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sieve", (config, _) => {
    @mode.Mode::new(
      "sieve",
      base => {
        let st : SieveState = {
          indent_unit: config.indent_unit,
          tokenize: Base,
          base_indent: base,
          indent: [],
        }
        st
      },
      has_indent=true,
      electric_chars="}",
    )
  })
  @mode.define_mime("application/sieve", @mode.ModeSpec::new("sieve"))
}

///|
fn init {
  register()
}
