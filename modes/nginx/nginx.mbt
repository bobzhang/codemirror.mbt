// nginx configuration mode (port of mode/nginx/nginx.js).

///|
using @js {type RegExp}

///|
fn word_set(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = word_set(keywords_str)

///|
let keywords_block : Map[String, Unit] = word_set(keywords_block_str)

///|
let keywords_important : Map[String, Unit] = word_set(keywords_important_str)

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
let meta_re : RegExp = RegExp::new("[\\w\\\\\\-]")

///|
let important_re : RegExp = RegExp::new("^\\s*\\w*")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let unit_re : RegExp = RegExp::new("[\\w.%]")

///|
let select_op_re : RegExp = RegExp::new("[,.+>*\\/]")

///|
let punc_re : RegExp = RegExp::new("[;{}:\\[\\]]")

///|
let brace_semi_re : RegExp = RegExp::new("^[\\{\\};]$")

///|
priv enum Tok {
  Base
  CComment
  SgmlComment
  Str(String)
}

///|
priv struct NginxState {
  indent_unit : Int32
  /// The type of the last token (a closure variable of the original).
  type_ : Ref[String?]
  mut tokenize : Tok
  base_indent : Int32
  stack : Array[String]
}

///|
fn ret(state : NginxState, style : String?, tp : String?) -> String? {
  state.type_.val = tp
  style
}

///|
fn token_base(stream : @mode.StringStream, state : NginxState) -> String? {
  ignore(stream.eat_while_re(word_re))
  let cur = stream.current()
  if keywords.contains(cur) {
    return Some("keyword")
  } else if keywords_block.contains(cur) {
    return Some("variable-2")
  } else if keywords_important.contains(cur) {
    return Some("string-2")
  }
  let ch = stream.next().unwrap_or("")
  if ch == "@" {
    ignore(stream.eat_while_re(meta_re))
    ret(state, Some("meta"), Some(stream.current()))
  } else if ch == "/" && stream.eat("*") is Some(_) {
    state.tokenize = CComment
    run(CComment, stream, state)
  } else if ch == "<" && stream.eat("!") is Some(_) {
    state.tokenize = SgmlComment
    run(SgmlComment, stream, state)
  } else if ch == "=" {
    ret(state, None, Some("compare"))
  } else if (ch == "~" || ch == "|") && stream.eat("=") is Some(_) {
    ret(state, None, Some("compare"))
  } else if ch == "\"" || ch == "'" {
    state.tokenize = Str(ch)
    run(Str(ch), stream, state)
  } else if ch == "#" {
    stream.skip_to_end()
    ret(state, Some("comment"), Some("comment"))
  } else if ch == "!" {
    ignore(stream.match_re(important_re))
    ret(state, Some("keyword"), Some("important"))
  } else if digit_re.matches(ch) {
    ignore(stream.eat_while_re(unit_re))
    ret(state, Some("number"), Some("unit"))
  } else if select_op_re.matches(ch) {
    ret(state, None, Some("select-op"))
  } else if punc_re.matches(ch) {
    ret(state, None, Some(ch))
  } else {
    ignore(stream.eat_while_re(meta_re))
    ret(state, Some("variable"), Some("variable"))
  }
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : NginxState) -> String? {
  match tok {
    Base => token_base(stream, state)
    CComment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if maybe_end && ch == "/" {
          state.tokenize = Base
          break
        }
        maybe_end = ch == "*"
      }
      ret(state, Some("comment"), Some("comment"))
    }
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
          break
        }
        escaped = !escaped && ch == "\\"
      }
      if !escaped {
        state.tokenize = Base
      }
      ret(state, Some("string"), Some("string"))
    }
  }
}

///|
impl @mode.ModeState for NginxState with fn copy(self) {
  { ..self, stack: self.stack.copy(), }
}

///|
impl @mode.ModeState for NginxState with fn token(self, stream) {
  let state = self
  if stream.eat_space() {
    return None
  }
  state.type_.val = None
  let mut style = run(state.tokenize, stream, state)
  let type_ = state.type_.val
  let context = state.stack.last()
  if type_ == Some("hash") && context == Some("rule") {
    style = Some("atom")
  } else if style == Some("variable") {
    if context == Some("rule") {
      style = Some("number")
    } else if context is None || context == Some("@media{") {
      style = Some("tag")
    }
  }
  if context == Some("rule") && brace_semi_re.matches(type_.unwrap_or("null")) {
    ignore(state.stack.pop())
  }
  if type_ == Some("{") {
    if context == Some("@media") {
      state.stack[state.stack.length() - 1] = "@media{"
    } else {
      state.stack.push("{")
    }
  } else if type_ == Some("}") {
    ignore(state.stack.pop())
  } else if type_ == Some("@media") {
    state.stack.push("@media")
  } else if context == Some("{") && type_ != Some("comment") {
    state.stack.push("rule")
  }
  style
}

///|
let close_re : RegExp = RegExp::new("^\\}")

///|
impl @mode.ModeState for NginxState with fn indent(self, text_after, _line) {
  let mut n = self.stack.length()
  if close_re.matches(text_after) {
    n -= if self.stack.last() == Some("rule") { 2 } else { 1 }
  }
  Some(self.base_indent + n * self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("nginx", (config, _) => {
    let type_ : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "nginx",
      base => {
        let st : NginxState = {
          indent_unit: config.indent_unit,
          type_,
          tokenize: Base,
          base_indent: base,
          stack: [],
        }
        st
      },
      has_indent=true,
      electric_chars="}",
    )
  })
  @mode.define_mime("text/x-nginx-conf", @mode.ModeSpec::new("nginx"))
}

///|
fn init {
  register()
}
