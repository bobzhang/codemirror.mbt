// ML-like languages mode (OCaml, F#, SML) (port of mode/mllike/mllike.js).

///|
using @js {type RegExp}

///|
let base_words : Array[String] = [
  "as", "do", "else", "end", "exception", "fun", "functor", "if", "in", "include",
  "let", "of", "open", "rec", "struct", "then", "type", "val", "while", "with",
]

///|
let comment_start_re : RegExp = RegExp::new("^\\*(?!\\))")

///|
let word_re : RegExp = RegExp::new("\\w")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let b_re : RegExp = RegExp::new("[bB]")

///|
let x_re : RegExp = RegExp::new("[xX]")

///|
let o_re : RegExp = RegExp::new("[oO]")

///|
let bin_re : RegExp = RegExp::new("[01]")

///|
let hex_re : RegExp = RegExp::new("[0-9a-fA-F]")

///|
let oct_re : RegExp = RegExp::new("[0-7]")

///|
let dec_re : RegExp = RegExp::new("[\\d_]")

///|
let frac_re : RegExp = RegExp::new("[\\d]")

///|
let e_re : RegExp = RegExp::new("[eE]")

///|
let exp_re : RegExp = RegExp::new("[\\d\\-+]")

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?|@\\.~:]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\xa1-\\uffff]")

///|
priv enum Tok {
  Base
  Str
  Comment
  LongString
}

///|
priv struct MlState {
  words : Map[String, String]
  slash_comments : Bool
  mut tokenize : Tok
  mut comment_level : Int32
  mut long_string : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : MlState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "\"" {
    state.tokenize = Str
    return run(Str, stream, state)
  }
  if ch == "{" {
    if stream.eat("|") is Some(_) {
      state.long_string = true
      state.tokenize = LongString
      return run(LongString, stream, state)
    }
  }
  if ch == "(" {
    if stream.matches(comment_start_re) {
      state.comment_level += 1
      state.tokenize = Comment
      return run(Comment, stream, state)
    }
  }
  if ch == "~" || ch == "?" {
    ignore(stream.eat_while_re(word_re))
    return Some("variable-2")
  }
  if ch == "`" {
    ignore(stream.eat_while_re(word_re))
    return Some("quote")
  }
  if ch == "/" && state.slash_comments && stream.eat("/") is Some(_) {
    stream.skip_to_end()
    return Some("comment")
  }
  if digit_re.matches(ch) {
    if ch == "0" && stream.eat_re(b_re) is Some(_) {
      ignore(stream.eat_while_re(bin_re))
    }
    if ch == "0" && stream.eat_re(x_re) is Some(_) {
      ignore(stream.eat_while_re(hex_re))
    }
    if ch == "0" && stream.eat_re(o_re) is Some(_) {
      ignore(stream.eat_while_re(oct_re))
    } else {
      ignore(stream.eat_while_re(dec_re))
      if stream.eat(".") is Some(_) {
        ignore(stream.eat_while_re(frac_re))
      }
      if stream.eat_re(e_re) is Some(_) {
        ignore(stream.eat_while_re(exp_re))
      }
    }
    return Some("number")
  }
  if operator_re.matches(ch) {
    return Some("operator")
  }
  if ident_re.matches(ch) {
    ignore(stream.eat_while_re(ident_re))
    return match state.words.get(stream.current()) {
      Some(s) => Some(s)
      None => Some("variable")
    }
  }
  None
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : MlState) -> String? {
  match tok {
    Base => token_base(stream, state)
    Str => {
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
    Comment => {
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
    LongString => {
      let mut prev = None
      while state.long_string {
        guard stream.next() is Some(next) else { break }
        if prev == Some("|") && next == "}" {
          state.long_string = false
        }
        prev = Some(next)
      }
      if !state.long_string {
        state.tokenize = Base
      }
      Some("string")
    }
  }
}

///|
impl @mode.ModeState for MlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for MlState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  run(self.tokenize, stream, self)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mllike", (_, spec) => {
    let words : Map[String, String] = Map([])
    for w in base_words {
      words[w] = "keyword"
    }
    match spec.get("extraWords") {
      Some(Object(o)) =>
        for k, v in o {
          if v is String(s) {
            words[k] = s
          }
        }
      _ => ()
    }
    let hint = @js.JsVal::array()
    for k, _ in words {
      hint.push(@js.JsVal::from_string(k))
    }
    @mode.register_helper("hintWords", "mllike", hint)
    let slash_comments = spec.get_bool("slashComments")
    @mode.Mode::new(
      "mllike",
      _ => {
        let st : MlState = {
          words,
          slash_comments,
          tokenize: Base,
          comment_level: 0,
          long_string: false,
        }
        st
      },
      block_comment_start="(*",
      block_comment_end="*)",
      line_comment?=if slash_comments { Some("//") } else { None },
    )
  })
  for entry in mime_specs {
    let (mime, text) = entry
    @mode.define_mime(
      mime,
      @mode.ModeSpec::from_json(@json.parse(text) catch { _ => Json::null() }),
    )
  }
}

///|
fn init {
  register()
}
