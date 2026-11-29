// Go mode (port of mode/go/go.js).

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
fn ascii_word(c : UInt16) -> Bool {
  match c {
    'a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' => true
    _ => false
  }
}

///|
/// Match the same numeric prefix as CodeMirror 5, including its leading-zero
/// branch and a standalone dot. An incomplete exponent stays in the stream.
fn number_length(rest : StringView) -> Int32 {
  lexmatch rest with longest {
    (re"^0[xX][0-9a-fA-F_]+" as n, after=_) => n.length()
    (re"^0[0-7_]*" as n, after=_) => n.length()
    (re"^[1-9][0-9_]*[.]?[0-9_]*([eE][+\-]?[0-9_]+)?" as n, after=_) =>
      n.length()
    (re"^[.][0-9_]+([eE][+\-]?[0-9_]+)?" as n, after=_) => n.length()
    _ => 1
  }
}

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
  Str(UInt16)
  Comment
}

///|
pub struct State {
  priv indent_unit : Int32
  priv mut cur_punc : String?
  priv mut tokenize : Tok?
  priv mut context : Ctx
  priv mut indented : Int32
}

///|
fn token_base(stream : StringStream, state : State) -> String? {
  guard !stream.eol() else { return None }
  let unit = stream.string[stream.pos]
  stream.pos += 1
  if unit == '"' || unit == '\'' || unit == '`' {
    state.tokenize = Some(Str(unit))
    return run(Str(unit), stream, state)
  }
  if (unit >= '0' && unit <= '9') || unit == '.' {
    let start = stream.pos - 1
    stream.pos = start + number_length(stream.string.clamped_view(start~))
    return Some("number")
  }
  if "[]{}(),;:.".contains_code_unit(unit) {
    state.cur_punc = Some(unit.to_int().unsafe_to_char().to_string())
    return None
  }
  if unit == '/' && !stream.eol() {
    if stream.string[stream.pos] == '*' {
      stream.pos += 1
      state.tokenize = Some(Comment)
      return run(Comment, stream, state)
    }
    if stream.string[stream.pos] == '/' {
      stream.pos = stream.string.length()
      return Some("comment")
    }
  }
  let operators = "+-*&^%:=<>!|/"
  if operators.contains_code_unit(unit) {
    while !stream.eol() &&
          operators.contains_code_unit(stream.string[stream.pos]) {
      stream.pos += 1
    }
    return Some("operator")
  }
  while !stream.eol() {
    let c = stream.string[stream.pos]
    guard ascii_word(c) || c == '$' || c >= 0xA1 else { break }
    stream.pos += 1
  }
  let cur = stream.current()
  if keywords.contains(cur) {
    if cur == "case" || cur == "default" {
      state.cur_punc = Some("case")
    }
    return Some("keyword")
  }
  if atoms.contains(cur) {
    return Some("atom")
  }
  Some("variable")
}

///|
fn run(tok : Tok, stream : StringStream, state : State) -> String? {
  match tok {
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while !stream.eol() {
        let next = stream.string[stream.pos]
        stream.pos += 1
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && quote != '`' && next == '\\'
      }
      if end || !(escaped || quote == '`') {
        state.tokenize = None
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while !stream.eol() {
        let ch = stream.string[stream.pos]
        stream.pos += 1
        if ch == '/' && maybe_end {
          state.tokenize = None
          break
        }
        maybe_end = ch == '*'
      }
      Some("comment")
    }
  }
}

///|
fn push_context(state : State, col : Int32, type_ : String) -> Unit {
  state.context = {
    indented: state.indented,
    column: col,
    type_,
    align: None,
    prev: Some(state.context),
  }
}

///|
fn pop_context(state : State) -> Unit {
  guard state.context.prev is Some(prev) else { return }
  let t = state.context.type_
  if t == ")" || t == "]" || t == "}" {
    state.indented = state.context.indented
  }
  state.context = prev
}

///|
fn State::read_token(state : State, stream : StringStream) -> String? {
  let ctx = state.context
  if stream.sol() {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = stream.indentation()
    if ctx.type_ == "case" {
      ctx.type_ = "}"
    }
  }
  if stream.eat_space() {
    return None
  }
  state.cur_punc = None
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
  let cur_punc = state.cur_punc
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
  style
}

///|
fn starts_label(text : StringView, keyword : String) -> Bool {
  text.has_prefix(keyword) &&
  (text.length() == keyword.length() || !ascii_word(text[keyword.length()]))
}

///|
priv enum Indentation {
  Pass
  Column(Int32)
  SwitchLabel(Int32)
}

///|
fn Indentation::columns(self : Indentation) -> Int32? {
  match self {
    Pass => None
    Column(n) | SwitchLabel(n) => Some(n)
  }
}

///|
fn State::indent_after(self : State, text_after : StringView) -> Indentation {
  if self.tokenize is Some(_) {
    return Pass
  }
  let ctx = self.context
  if ctx.type_ == "case" &&
    (starts_label(text_after, "case") || starts_label(text_after, "default")) {
    return SwitchLabel(ctx.indented)
  }
  let closing = ctx.type_.length() == 1 &&
    text_after.length() > 0 &&
    text_after[0] == ctx.type_[0]
  if ctx.align == Some(true) {
    Column(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Column(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
/// Start an independent Go tokenizer at the given base indentation.
pub fn State::new(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
  {
    indent_unit,
    cur_punc: None,
    tokenize: None,
    context: {
      indented: base - indent_unit,
      column: 0,
      type_: "top",
      align: Some(false),
      prev: None,
    },
    indented: 0,
  }
}
