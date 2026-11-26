// Common Lisp mode (port of mode/commonlisp/commonlisp.js).

///|
using @js {type RegExp}

///|
let special_form : RegExp = RegExp::new(
  "^(block|let*|return-from|catch|load-time-value|setq|eval-when|locally|symbol-macrolet|flet|macrolet|tagbody|function|multiple-value-call|the|go|multiple-value-prog1|throw|if|progn|unwind-protect|labels|progv|let|quote)$",
)

///|
let assume_body : RegExp = RegExp::new(
  "^with|^def|^do|^prog|case$|^cond$|bind$|when$|unless$",
)

///|
let num_literal : RegExp = RegExp::new(
  "^(?:[+\\-]?(?:\\d+|\\d*\\.\\d+)(?:[efd][+\\-]?\\d+)?|[+\\-]?\\d+(?:\\/[+\\-]?\\d+)?|#b[+\\-]?[01]+|#o[+\\-]?[0-7]+|#x[+\\-]?[\\da-f]+)",
)

///|
let symbol : RegExp = RegExp::new("[^\\s'`,@()\\[\\]\";]")

///|
let quote_re : RegExp = RegExp::new("['`,@]")

///|
let reader_re : RegExp = RegExp::new("[+\\-=\\.']")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let digits_hash_re : RegExp = RegExp::new("^\\d*#")

///|
priv enum IndentTo {
  Null
  Next
  At(Int32)
}

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  prev : Ctx?
  start : Int32
  mut indent_to : IndentTo
}

///|
priv enum Tok {
  Base
  InString
  InComment
}

///|
priv struct LispState {
  indent_unit : Int32
  /// The type of the current token (a closure variable of the original).
  type_ : Ref[String?]
  mut ctx : Ctx
  mut last_type : String?
  mut tokenize : Tok
}

///|
fn read_sym(stream : @mode.StringStream) -> String {
  while stream.next() is Some(ch) {
    if ch == "\\" {
      ignore(stream.next())
    } else if !symbol.matches(ch) {
      stream.back_up(1)
      break
    }
  }
  stream.current()
}

///|
fn base(stream : @mode.StringStream, state : LispState) -> String? {
  if stream.eat_space() {
    state.type_.val = Some("ws")
    return None
  }
  if stream.matches(num_literal) {
    return Some("number")
  }
  let mut ch = stream.next().unwrap_or("undefined")
  if ch == "\\" {
    ch = stream.next().unwrap_or("undefined")
  }
  if ch == "\"" {
    state.tokenize = InString
    in_string(stream, state)
  } else if ch == "(" {
    state.type_.val = Some("open")
    Some("bracket")
  } else if ch == ")" || ch == "]" {
    state.type_.val = Some("close")
    Some("bracket")
  } else if ch == ";" {
    stream.skip_to_end()
    state.type_.val = Some("ws")
    Some("comment")
  } else if quote_re.matches(ch) {
    None
  } else if ch == "|" {
    if stream.skip_to("|") {
      ignore(stream.next())
      Some("symbol")
    } else {
      stream.skip_to_end()
      Some("error")
    }
  } else if ch == "#" {
    let ch = stream.next().unwrap_or("undefined")
    if ch == "(" {
      state.type_.val = Some("open")
      Some("bracket")
    } else if reader_re.matches(ch) {
      None
    } else if digit_re.matches(ch) && stream.matches(digits_hash_re) {
      None
    } else if ch == "|" {
      state.tokenize = InComment
      in_comment(stream, state)
    } else if ch == ":" {
      ignore(read_sym(stream))
      Some("meta")
    } else if ch == "\\" {
      ignore(stream.next())
      ignore(read_sym(stream))
      Some("string-2")
    } else {
      Some("error")
    }
  } else {
    let name = read_sym(stream)
    if name == "." {
      return None
    }
    state.type_.val = Some("symbol")
    let first = @js.str_char_at(name, 0)
    if name == "nil" || name == "t" || first == ":" {
      return Some("atom")
    }
    if state.last_type == Some("open") &&
      (special_form.matches(name) || assume_body.matches(name)) {
      return Some("keyword")
    }
    if first == "&" {
      return Some("variable-2")
    }
    Some("variable")
  }
}

///|
fn in_string(stream : @mode.StringStream, state : LispState) -> String? {
  let mut escaped = false
  while stream.next() is Some(next) {
    if next == "\"" && !escaped {
      state.tokenize = Base
      break
    }
    escaped = !escaped && next == "\\"
  }
  Some("string")
}

///|
fn in_comment(stream : @mode.StringStream, state : LispState) -> String? {
  let mut last = None
  while stream.next() is Some(next) {
    if next == "#" && last == Some("|") {
      state.tokenize = Base
      break
    }
    last = Some(next)
  }
  state.type_.val = Some("ws")
  Some("comment")
}

///|
impl @mode.ModeState for LispState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for LispState with fn token(self, stream) {
  let state = self
  if stream.sol() && !(state.ctx.indent_to is At(_)) {
    state.ctx.indent_to = At(state.ctx.start + 1)
  }
  state.type_.val = None
  let style = match state.tokenize {
    Base => base(stream, state)
    InString => in_string(stream, state)
    InComment => in_comment(stream, state)
  }
  let type_ = state.type_.val
  if type_ != Some("ws") {
    if state.ctx.indent_to is Null {
      if type_ == Some("symbol") && assume_body.matches(stream.current()) {
        state.ctx.indent_to = At(state.ctx.start + state.indent_unit)
      } else {
        state.ctx.indent_to = Next
      }
    } else if state.ctx.indent_to is Next {
      state.ctx.indent_to = At(stream.column())
    }
    state.last_type = type_
  }
  if type_ == Some("open") {
    state.ctx = {
      prev: Some(state.ctx),
      start: stream.column(),
      indent_to: Null,
    }
  } else if type_ == Some("close") {
    state.ctx = state.ctx.prev.unwrap_or(state.ctx)
  }
  style
}

///|
impl @mode.ModeState for LispState with fn indent(self, _text_after, _line) {
  match self.ctx.indent_to {
    At(i) => Some(i)
    _ => Some(self.ctx.start + 1)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("commonlisp", (config, _) => {
    let type_ : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "commonlisp",
      _ => {
        let st : LispState = {
          indent_unit: config.indent_unit,
          type_,
          ctx: { prev: None, start: 0, indent_to: At(0), },
          last_type: None,
          tokenize: Base,
        }
        st
      },
      has_indent=true,
      line_comment=";;",
      block_comment_start="#|",
      block_comment_end="|#",
      props={
        "closeBrackets": { "pairs": "()[]{}\"\"" },
        "fold": Json::string("brace-paren"),
      },
    )
  })
  @mode.define_mime("text/x-common-lisp", @mode.ModeSpec::new("commonlisp"))
}

///|
fn init {
  register()
}
