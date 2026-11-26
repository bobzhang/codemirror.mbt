// Turtle (RDF) mode (port of mode/turtle/turtle.js).

///|
using @js {type RegExp}

///|
let keywords : RegExp = RegExp::new("^(?:@prefix|@base|a)$", flags="i")

///|
let operator_chars : RegExp = RegExp::new("[*+\\-<>=&|]")

///|
let iri_guard_re : RegExp = RegExp::new("^[\\s\\u00a0=]")

///|
let iri_re : RegExp = RegExp::new("^[^\\s\\u00a0>]*>?")

///|
let punc_re : RegExp = RegExp::new("[{}\\(\\),\\.;\\[\\]]")

///|
let word_re : RegExp = RegExp::new("[_\\w\\d]")

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv enum Tok {
  Base
  Literal(String)
}

///|
priv struct TurtleState {
  indent_unit : Int32
  /// A closure variable of the original, shared by all states.
  cur_punc : Ref[String?]
  mut tokenize : Tok
  mut context : Ctx?
  mut indent : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : TurtleState) -> String? {
  let ch = stream.next().unwrap_or("")
  state.cur_punc.val = None
  if ch == "<" && !stream.matches(iri_guard_re, consume=false) {
    ignore(stream.match_re(iri_re))
    Some("atom")
  } else if ch == "\"" || ch == "'" {
    state.tokenize = Literal(ch)
    token_literal(ch, stream, state)
  } else if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    None
  } else if ch == "#" {
    stream.skip_to_end()
    Some("comment")
  } else if operator_chars.matches(ch) {
    ignore(stream.eat_while_re(operator_chars))
    None
  } else if ch == ":" {
    Some("operator")
  } else {
    ignore(stream.eat_while_re(word_re))
    if stream.peek() == Some(":") {
      Some("variable-3")
    } else {
      let word = stream.current()
      if keywords.matches(word) {
        return Some("meta")
      }
      if ch >= "A" && ch <= "Z" {
        Some("comment")
      } else {
        Some("keyword")
      }
    }
  }
}

///|
fn token_literal(
  quote : String,
  stream : @mode.StringStream,
  state : TurtleState,
) -> String? {
  let mut escaped = false
  while stream.next() is Some(ch) {
    if ch == quote && !escaped {
      state.tokenize = Base
      break
    }
    escaped = !escaped && ch == "\\"
  }
  Some("string")
}

///|
fn push_context(state : TurtleState, type_ : String, col : Int32) -> Unit {
  state.context = Some({
    prev: state.context,
    indent: state.indent,
    col,
    type_,
    align: None,
  })
}

///|
fn pop_context(state : TurtleState) -> Unit {
  match state.context {
    Some(c) => {
      state.indent = c.indent
      state.context = c.prev
    }
    None => ()
  }
}

///|
let value_style_re : RegExp = RegExp::new("atom|string|variable")

///|
impl @mode.ModeState for TurtleState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for TurtleState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    match state.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
    state.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let style = match state.tokenize {
    Base => token_base(stream, state)
    Literal(q) => token_literal(q, stream, state)
  }
  if style != Some("comment") {
    match state.context {
      Some(c) if c.align is None && c.type_ != "pattern" => c.align = Some(true)
      _ => ()
    }
  }
  let is_pattern = fn() {
    match state.context {
      Some(c) => c.type_ == "pattern"
      None => false
    }
  }
  match state.cur_punc.val {
    Some("(") => push_context(state, ")", stream.column())
    Some("[") => push_context(state, "]", stream.column())
    Some("{") => push_context(state, "}", stream.column())
    Some("]" | "}" | ")" as p) => {
      while is_pattern() {
        pop_context(state)
      }
      match state.context {
        Some(c) if c.type_ == p => pop_context(state)
        _ => ()
      }
    }
    Some(".") if is_pattern() => pop_context(state)
    _ =>
      if value_style_re.matches(style.unwrap_or("null")) {
        match state.context {
          Some(c) =>
            if c.type_ == "}" || c.type_ == "]" {
              push_context(state, "pattern", stream.column())
            } else if c.type_ == "pattern" && c.align != Some(true) {
              c.align = Some(true)
              c.col = stream.column()
            }
          None => ()
        }
      }
  }
  style
}

///|
impl @mode.ModeState for TurtleState with fn indent(self, text_after, _line) {
  let first_char = @js.str_char_at(text_after, 0)
  let mut context = self.context
  if first_char == "]" || first_char == "}" {
    while context is Some(c) && c.type_ == "pattern" {
      context = c.prev
    }
  }
  match context {
    None => Some(0)
    Some(c) => {
      let closing = first_char == c.type_
      if c.type_ == "pattern" {
        Some(c.col)
      } else if c.align == Some(true) {
        Some(c.col + (if closing { 0 } else { 1 }))
      } else {
        Some(c.indent + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
pub fn turtle_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let cur_punc : Ref[String?] = { val: None, }
  @mode.Mode::new(
    "turtle",
    _ => {
      let st : TurtleState = {
        indent_unit: config.indent_unit,
        cur_punc,
        tokenize: Base,
        context: None,
        indent: 0,
      }
      st
    },
    has_indent=true,
    line_comment="#",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("turtle", turtle_mode)
  @mode.define_mime("text/turtle", @mode.ModeSpec::new("turtle"))
}

///|
fn init {
  register()
}
