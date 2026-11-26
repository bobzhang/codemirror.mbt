// Go mode (port of mode/go/go.js).

///|
using @js {type RegExp}

///|
let keywords : Array[String] = [
  "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
  "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range",
  "return", "select", "struct", "switch", "type", "var", "bool", "byte", "complex64",
  "complex128", "float32", "float64", "int8", "int16", "int32", "int64", "string",
  "uint8", "uint16", "uint32", "uint64", "int", "uint", "uintptr", "error", "rune",
  "any", "comparable",
]

///|
let atoms : Array[String] = [
  "true", "false", "iota", "nil", "append", "cap", "close", "complex", "copy", "delete",
  "imag", "len", "make", "new", "panic", "print", "println", "real", "recover",
]

///|
let operator_re : RegExp = RegExp::new("[+\\-*&^%:=<>!|\\/]")

///|
let number_start_re : RegExp = RegExp::new("[\\d\\.]")

///|
let frac_re : RegExp = RegExp::new("^[0-9_]+([eE][\\-+]?[0-9_]+)?")

///|
let hex_re : RegExp = RegExp::new("^[xX][0-9a-fA-F_]+")

///|
let oct_re : RegExp = RegExp::new("^[0-7_]+")

///|
let dec_re : RegExp = RegExp::new("^[0-9_]*\\.?[0-9_]*([eE][\\-+]?[0-9_]+)?")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]{}\\(\\),;\\:\\.]")

///|
let ident_re : RegExp = RegExp::new("[\\w\\$_\\xa1-\\uffff]")

///|
/// Contexts are shared between copies of the state (their type is updated
/// in place), as in the original.
priv struct Ctx {
  indented : Int32
  column : Int32
  mut type_ : String
  mut align : Bool?
  prev : Ctx?
}

///|
priv enum Tok {
  Str(String)
  Comment
}

///|
priv struct GoState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
  mut start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : GoState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "\"" || ch == "'" || ch == "`" {
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  if number_start_re.matches(ch) {
    if ch == "." {
      ignore(stream.match_re(frac_re))
    } else if ch == "0" {
      if !stream.matches(hex_re) {
        ignore(stream.match_re(oct_re))
      }
    } else {
      ignore(stream.match_re(dec_re))
    }
    return Some("number")
  }
  if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    return None
  }
  if ch == "/" {
    if stream.eat("*") is Some(_) {
      state.tokenize = Some(Comment)
      return run(Comment, stream, state)
    }
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(ident_re))
  let cur = stream.current()
  if keywords.contains(cur) {
    if cur == "case" || cur == "default" {
      state.cur_punc.val = Some("case")
    }
    return Some("keyword")
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  Some("variable")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : GoState) -> String? {
  match tok {
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && quote != "`" && next == "\\"
      }
      if end || !(escaped || quote == "`") {
        state.tokenize = None
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == "/" && maybe_end {
          state.tokenize = None
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
  }
}

///|
fn push_context(state : GoState, col : Int32, type_ : String) -> Unit {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
}

///|
fn pop_context(state : GoState) -> Unit {
  guard state.context.prev is Some(prev) else { return }
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  state.context = prev
}

///|
impl @mode.ModeState for GoState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for GoState with fn token(self, stream) {
  let state = self
  let ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    state.start_of_line = true
    if ctx.type_ == "case" {
      ctx.type_ = "}"
    }
  }
  if stream.eat_space() {
    return None
  }
  state.cur_punc.val = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") {
    return style
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.cur_punc.val
  if cur_punc == Some("{") {
    push_context(state, stream.column(), "}")
  } else if cur_punc == Some("[") {
    push_context(state, stream.column(), "]")
  } else if cur_punc == Some("(") {
    push_context(state, stream.column(), ")")
  } else if cur_punc == Some("case") {
    ctx.type_ = "case"
  } else if cur_punc == Some("}") && ctx.type_ == "}" {
    pop_context(state)
  } else if cur_punc == Some(ctx.type_) {
    pop_context(state)
  }
  state.start_of_line = false
  style
}

///|
let case_re : RegExp = RegExp::new("^(?:case|default)\\b")

///|
impl @mode.ModeState for GoState with fn indent(self, text_after, _line) {
  if self.tokenize is Some(_) {
    return None
  }
  let ctx = self.context
  let first_char = @js.str_char_at(text_after, 0)
  if ctx.type_ == "case" && case_re.matches(text_after) {
    self.context.type_ = "}"
    return Some(ctx.indented)
  }
  let closing = first_char == ctx.type_
  if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
pub fn go_mode(config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  let cur_punc : Ref[String?] = { val: None, }
  @mode.Mode::new(
    "go",
    basecolumn => {
      let st : GoState = {
        indent_unit: config.indent_unit,
        cur_punc,
        tokenize: None,
        context: {
          indented: basecolumn - config.indent_unit,
          column: 0,
          type_: "top",
          align: Some(false),
          prev: None,
        },
        indented: 0,
        start_of_line: true,
      }
      st
    },
    has_indent=true,
    electric_chars="{}):",
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment="//",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("go", go_mode)
  @mode.define_mime("text/x-go", @mode.ModeSpec::new("go"))
}

///|
fn init {
  register()
}
