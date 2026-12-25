///|
/// Scopes are shared between copies of the state (their alignment is
/// updated in place), as in the original.
priv struct Scope {
  offset : Int32
  block_offset : Int32
  type_ : String
  prev : Scope?
  mut align : Bool?
  align_offset : Int32
}

///|
priv enum Tok {
  Base
  /// Delimiter, single line, and the style (shared, as the original's
  /// closure variable, which turns into "error" after an unterminated
  /// single-line string when `singleLineStringErrors` is set).
  Str(String, Bool, Ref[String])
  LongComment
}

///|
struct State {
  indent_unit : Int32
  single_line_string_errors : Bool
  mut tokenize : Tok
  mut scope : Scope
  mut prop : Bool
  mut dedent : Bool
}

///|
fn indent(stream : Cursor, state : State, type_ : String) -> Unit {
  let offset = state.scope.block_offset + state.indent_unit
  let mut align : Bool? = Some(false)
  let mut align_offset = 0
  if type_ != "coffee" {
    align = None
    align_offset = (stream.column)(stream.start) + stream.current().length()
  } else if state.scope.align == Some(true) {
    state.scope.align = Some(false)
  }
  state.scope = {
    offset,
    block_offset: if type_ is ("coffee" | "}") {
      offset
    } else {
      state.scope.block_offset
    },
    type_,
    prev: Some(state.scope),
    align,
    align_offset,
  }
}

///|
fn dedent(stream : Cursor, state : State) -> Bool {
  guard state.scope.prev is Some(_) else { return false }
  if state.scope.type_ == "coffee" {
    let indent = (stream.indentation)()
    let mut matched = false
    let mut scope = Some(state.scope)
    while scope is Some(s) {
      if indent == s.offset {
        matched = true
        break
      }
      scope = s.prev
    }
    if !matched {
      return true
    }
    while state.scope.prev is Some(p) && state.scope.offset != indent {
      state.scope = p
    }
    false
  } else {
    state.scope = state.scope.prev.unwrap()
    false
  }
}

///|
fn token_lexer(stream : Cursor, state : State) -> String? {
  let style = run(state.tokenize, stream, state)
  let current = stream.current()
  // Handle scope changes.
  if current == "return" {
    state.dedent = true
  }
  if ((current == "->" || current == "=>") && stream.eol()) ||
    style == Some("indent") {
    indent(stream, state, "coffee")
  }
  let delimiter_index = "[({".find(current)
  if delimiter_index is Some(index) {
    indent(stream, state, "])}"[index:index + 1].to_owned())
  }
  if indent_keyword(current, 0) > 0 {
    indent(stream, state, "coffee")
  }
  if current == "then" {
    ignore(dedent(stream, state))
  }
  if style == Some("dedent") {
    if dedent(stream, state) {
      return Some("error")
    }
  }
  if "])}".contains(current) {
    while state.scope.type_ == "coffee" && state.scope.prev is Some(p) {
      state.scope = p
    }
    if state.scope.type_ == current {
      match state.scope.prev {
        Some(p) => state.scope = p
        None => ()
      }
    }
  }
  if state.dedent && stream.eol() {
    if state.scope.type_ == "coffee" && state.scope.prev is Some(p) {
      state.scope = p
    }
    state.dedent = false
  }
  style
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  let state = self
  let fill_align = if state.scope.align is None {
    Some(state.scope)
  } else {
    None
  }
  match fill_align {
    Some(s) if stream.sol() => s.align = Some(false)
    _ => ()
  }
  let style = token_lexer(stream, state)
  match style {
    Some(s) if s != "" && s != "comment" => {
      match fill_align {
        Some(f) => f.align = Some(true)
        None => ()
      }
      state.prop = s == "punctuation" && stream.current() == "."
    }
    _ => ()
  }
  style
}

///|
/// Return the indentation for a source line in visual columns, ignoring its
/// existing indentation.
pub fn State::indent(self : State, line : String) -> Int32 {
  self.indent_before(line.get(@tokenizer.whitespace_end(line, 0)))
}

///|
/// Compute indentation from the first unit after the cursor.
pub fn State::indent_before(self : State, first : UInt16?) -> Int32 {
  if !(self.tokenize is Base) {
    return 0
  }
  let mut scope = self.scope
  let closer = first is Some(']' | ')' | '}')
  if closer {
    while scope.type_ == "coffee" && scope.prev is Some(p) {
      scope = p
    }
  }
  let closes = closer && scope.type_.get(0) == first
  if scope.align == Some(true) {
    scope.align_offset - (if closes { 1 } else { 0 })
  } else if closes {
    scope.prev.unwrap_or(scope).offset
  } else {
    scope.offset
  }
}

///|
/// Start a CoffeeScript document. The base indentation is measured in columns.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  base~ : Int32 = 0,
  single_line_string_errors~ : Bool = false,
) -> State {
  {
    indent_unit,
    single_line_string_errors,
    tokenize: Base,
    scope: {
      offset: base,
      block_offset: base,
      type_: "coffee",
      prev: None,
      align: Some(false),
      align_offset: 0,
    },
    prop: false,
    dedent: false,
  }
}

///|
/// Highlight one line, retaining block, string and bracket scopes. Tabs expand to eight columns by default.
///
/// ```mbt check
/// test {
///   let s = @coffeescript.State::new(indent_unit=3)
///   assert_eq(s.tokenize_line("if x")[0].style, Some("keyword"))
///   assert_eq(s.indent("value"), 3)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let read = self.reader(
    @tokenizer.Line::new(line, tab_size~),
    @tokenizer.scalar_width,
  )
  @tokenizer.spans(line, pos => read(pos, pos)).collect()
}

///|
/// Read one editor token on a physical line, with raw UTF-16 cursor positions.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, _ => 1)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  width : (UInt16) -> Int32,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(source, (line, offset) => {
    let stream : Cursor = {
      line,
      pos: 0,
      start: 0,
      line_start: source.start + offset,
      width,
      slice: (a, b) => @lexer.token_text(line, a, b),
      indentation: () => source.indentation(),
      column: at => source.column(at - offset),
    }
    (start, pos) => {
      stream.start = start
      stream.pos = pos
      let style = self.read(stream)
      (stream.pos, style)
    }
  })
}

///|
/// Return scalar-aligned, line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@coffeescript.tokenize("@x")[0][0].style, Some("property"))
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
