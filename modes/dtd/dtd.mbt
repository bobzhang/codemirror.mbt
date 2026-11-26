// DTD mode (port of mode/dtd/dtd.js).

///|
using @js {type RegExp}

///|
priv enum Tok {
  Base
  SgmlComment
  Str(String)
  InBlock(String, String)
}

///|
priv struct DtdState {
  indent_unit : Int32
  /// The type of the last token, shared by all states of a mode instance
  /// (a closure variable in the original).
  last_type : Ref[String?]
  mut tokenize : Tok
  base_indent : Int32
  stack : Array[String]
}

///|
let dash_re : RegExp = RegExp::new("[\\-]")

///|
let word_re : RegExp = RegExp::new("[\\w]")

///|
let punc_re : RegExp = RegExp::new("[\\(\\)\\[\\]\\-\\.,\\+\\?>]")

///|
let tag_re : RegExp = RegExp::new("[a-zA-Z\\?\\+\\d]")

///|
let qp_re : RegExp = RegExp::new("\\?|\\+")

///|
let other_re : RegExp = RegExp::new("[\\w\\\\\\-_%.{,]")

///|
fn ret(state : DtdState, style : String?, tp : String?) -> String? {
  state.last_type.val = tp
  style
}

///|
fn token_base(stream : @mode.StringStream, state : DtdState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "<" && stream.eat("!") is Some(_) {
    if stream.eat_while_re(dash_re) {
      state.tokenize = SgmlComment
      return run(SgmlComment, stream, state)
    } else if stream.eat_while_re(word_re) {
      return ret(state, Some("keyword"), Some("doindent"))
    }
    // Falls through to the end of the original's if/else chain.
    None
  } else if ch == "<" && stream.eat("?") is Some(_) {
    // xml declaration
    state.tokenize = InBlock("meta", "?>")
    ret(state, Some("meta"), Some(ch))
  } else if ch == "#" && stream.eat_while_re(word_re) {
    ret(state, Some("atom"), Some("tag"))
  } else if ch == "|" {
    ret(state, Some("keyword"), Some("separator"))
  } else if punc_re.matches(ch) {
    ret(state, None, Some(ch))
  } else if ch == "\"" || ch == "'" {
    state.tokenize = Str(ch)
    run(Str(ch), stream, state)
  } else if stream.eat_while_re(tag_re) {
    let sc = stream.current()
    if qp_re.matches(@js.str_slice(sc, sc.length() - 1, sc.length())) {
      stream.back_up(1)
    }
    ret(state, Some("tag"), Some("tag"))
  } else if ch == "%" || ch == "*" {
    ret(state, Some("number"), Some("number"))
  } else {
    ignore(stream.eat_while_re(other_re))
    ret(state, None, None)
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : DtdState) -> String? {
  match tok {
    Base => token_base(stream, state)
    SgmlComment => {
      let mut dashes = 0
      while stream.next() is Some(ch) {
        if dashes >= 2 && ch == ">" {
          state.tokenize = Base
          break
        }
        dashes = if ch == "-" { dashes + 1 } else { 0 }
      }
      ret(state, Some("comment"), Some("comment"))
    }
    Str(quote) => {
      let mut escaped = false
      while stream.next() is Some(ch) {
        if ch == quote && !escaped {
          state.tokenize = Base
          break
        }
        escaped = !escaped && ch == "\\"
      }
      ret(state, Some("string"), Some("tag"))
    }
    InBlock(style, terminator) => {
      while !stream.eol() {
        if stream.match_str(terminator) {
          state.tokenize = Base
          break
        }
        ignore(stream.next())
      }
      Some(style)
    }
  }
}

///|
impl @mode.ModeState for DtdState with fn copy(self) {
  { ..self, stack: self.stack.copy(), }
}

///|
impl @mode.ModeState for DtdState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  let style = run(state.tokenize, stream, state)
  let context = state.stack.last()
  let type_ = state.last_type.val
  let cur = stream.current()
  if cur == "[" || type_ == Some("doindent") || type_ == Some("[") {
    state.stack.push("rule")
  } else if type_ == Some("endtag") {
    state.stack[state.stack.length() - 1] = "endtag"
  } else if cur == "]" ||
    type_ == Some("]") ||
    (type_ == Some(">") && context == Some("rule")) {
    ignore(state.stack.pop())
  } else if type_ == Some("[") {
    state.stack.push("[")
  }
  style
}

///|
impl @mode.ModeState for DtdState with fn indent(self, text_after, _line) {
  let state = self
  let type_ = state.last_type.val
  let mut n = state.stack.length()
  let len = text_after.length()
  let top = state.stack.last()
  if @js.str_char_at(text_after, 0) == "]" {
    n -= 1
  } else if @js.str_slice(text_after, len - 1, len) == ">" {
    let first = @js.str_slice(text_after, 0, 1)
    if first == "<" {

    } else if type_ == Some("doindent") && len > 1 {

    } else if type_ == Some("doindent") {
      n -= 1
    } else if type_ == Some(">") && len > 1 {

    } else if type_ == Some("tag") && text_after != ">" {

    } else if type_ == Some("tag") && top == Some("rule") {
      n -= 1
    } else if type_ == Some("tag") {
      n += 1
    } else if text_after == ">" && top == Some("rule") && type_ == Some(">") {
      n -= 1
    } else if text_after == ">" && top == Some("rule") {

    } else if first != "<" && first == ">" {
      n = n - 1
    } else if text_after == ">" {

    } else {
      n = n - 1
    }
    //over rule them all
    if type_ is None || type_ == Some("]") {
      n -= 1
    }
  }
  Some(state.base_indent + n * state.indent_unit)
}

///|
pub fn dtd_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let last_type : Ref[String?] = { val: None, }
  @mode.Mode::new(
    "dtd",
    base => {
      let st : DtdState = {
        indent_unit: config.indent_unit,
        last_type,
        tokenize: Base,
        base_indent: base,
        stack: [],
      }
      st
    },
    has_indent=true,
    electric_chars="]>",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dtd", dtd_mode)
  @mode.define_mime("application/xml-dtd", @mode.ModeSpec::new("dtd"))
}

///|
fn init {
  register()
}
