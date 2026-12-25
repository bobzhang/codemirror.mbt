// Go mode (port of mode/go/go.js).

///|
let keywords : Array[StringView] = [
  "break", "case", "chan", "const", "continue", "default", "defer", "else", "fallthrough",
  "for", "func", "go", "goto", "if", "import", "interface", "map", "package", "range",
  "return", "select", "struct", "switch", "type", "var", "bool", "byte", "complex64",
  "complex128", "float32", "float64", "int8", "int16", "int32", "int64", "string",
  "uint8", "uint16", "uint32", "uint64", "int", "uint", "uintptr", "error", "rune",
  "any", "comparable",
]

///|
let atoms : Array[StringView] = [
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
struct State {
  indent_unit : Int32
  mut cur_punc : String?
  mut tokenize : Tok?
  mut context : Ctx
  mut indented : Int32
}

///|
priv struct Cursor {
  string : String
  start : Int32
  mut pos : Int32
}

///|
fn Cursor::eol(self : Cursor) -> Bool {
  self.pos >= self.string.length()
}

///|
fn Cursor::current(self : Cursor) -> StringView {
  // The host's token may start before the Go reader begins (String.slice).
  // This raw view is only compared code-unit-for-code-unit with ASCII words.
  let length = self.string.length()
  let start = if self.start < 0 {
    (length + self.start).max(0)
  } else {
    self.start
  }
  let end = self.pos.clamp(min=0, max=length)
  self.string.unsafe_view(start=start.min(end), end~)
}

///|
fn token_base(stream : Cursor, state : State) -> String? {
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
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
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
/// Read one CodeMirror token at a UTF-16 position. The host supplies its
/// token start, logical start-of-line flag, and the visual columns of its
/// current stream. Columns are requested only when an indentation context
/// needs them.
pub fn State::read_token(
  state : State,
  line : String,
  start : Int32,
  pos : Int32,
  sol~ : Bool,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let ctx = state.context
  if sol {
    if ctx.align is None {
      ctx.align = Some(false)
    }
    state.indented = indentation()
    if ctx.type_ == "case" {
      ctx.type_ = "}"
    }
  }
  if pos >= 0 && pos < line.length() && @tokenizer.is_space(line[pos]) {
    return (@tokenizer.whitespace_end(line, pos + 1), None)
  }
  let stream = Cursor::{ string: line, start, pos, }
  state.cur_punc = None
  let style = match state.tokenize {
    Some(t) => run(t, stream, state)
    None => token_base(stream, state)
  }
  if style == Some("comment") {
    return (stream.pos, style)
  }
  if ctx.align is None {
    ctx.align = Some(true)
  }
  let cur_punc = state.cur_punc
  if cur_punc == Some("{") {
    push_context(state, column(), "}")
  } else if cur_punc == Some("[") {
    push_context(state, column(), "]")
  } else if cur_punc == Some("(") {
    push_context(state, column(), ")")
  } else if cur_punc == Some("case") {
    ctx.type_ = "case"
  } else if cur_punc == Some("}") && ctx.type_ == "}" {
    pop_context(state)
  } else if cur_punc == Some(ctx.type_) {
    pop_context(state)
  }
  (stream.pos, style)
}

///|
fn starts_label(text : StringView, keyword : String) -> Bool {
  text.has_prefix(keyword) &&
  (text.length() == keyword.length() || !ascii_word(text[keyword.length()]))
}

///|
/// Indent text with the leading whitespace already removed. An editor can
/// consume a pending switch label when applying indentation. A preview keeps
/// the label for subsequent queries.
pub fn State::indent_after(
  self : State,
  text_after : StringView,
  consume_switch_label~ : Bool = false,
) -> Int32? {
  if self.tokenize is Some(_) {
    return None
  }
  let ctx = self.context
  if ctx.type_ == "case" &&
    (starts_label(text_after, "case") || starts_label(text_after, "default")) {
    if consume_switch_label {
      ctx.type_ = "}"
    }
    return Some(ctx.indented)
  }
  let closing = ctx.type_.length() == 1 &&
    text_after.length() > 0 &&
    text_after[0] == ctx.type_[0]
  if ctx.align == Some(true) {
    Some(ctx.column + (if closing { 0 } else { 1 }))
  } else {
    Some(ctx.indented + (if closing { 0 } else { self.indent_unit }))
  }
}

///|
/// Copy a checkpoint with CodeMirror's shared delimiter contexts.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Start an independent Go tokenizer at the given base indentation.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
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
