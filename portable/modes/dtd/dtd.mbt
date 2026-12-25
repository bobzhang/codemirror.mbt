// DTD highlighting and indentation from CodeMirror 5.

///|
priv enum Context {
  Base
  Comment
  Quoted(UInt16)
  ProcessingInstruction
}

///|
priv enum Kind {
  Unspecified
  Declaration
  Tag
  OpenBracket
  CloseBracket
  CloseAngle
  Other
}

///|
struct State {
  indent_unit : Int32
  base : Int32
  last : Ref[Kind]
  mut context : Context
  mut depth : Int32
}

///|
/// Start a DTD document with its own token and indentation state.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2, base~ : Int32 = 0) -> State {
  { indent_unit, base, last: Ref(Unspecified), context: Base, depth: 0, }
}

///|
fn slice_index(length : Int32, offset : Int32) -> Int32 {
  if offset < 0 {
    (length + offset).max(0)
  } else {
    offset.min(length)
  }
}

///|
fn find_from(line : String, start : Int32, needle : StringView) -> Int32? {
  // Both terminators are ASCII. Advancing past a trailing surrogate cannot
  // skip their first code unit.
  let view = line.clamped_view(start=start.max(0))
  view.find(needle).map(i => view.start_offset() + i)
}

///|
fn State::processing_instruction(
  self : State,
  line : String,
  pos : Int32,
) -> Int32 {
  if pos < 0 {
    // A negative StringStream.match first searches the suffix relative to
    // the end, while advances and the returned offset use the raw cursor.
    let from = slice_index(line.length(), pos)
    if find_from(line, from, "?>") is Some(close) {
      self.context = Base
      return if close == 0 && pos < -line.length() {
        pos + 2
      } else {
        close - line.length() + 2
      }
    }
  }
  if find_from(line, pos, "?>") is Some(close) {
    self.context = Base
    return close + 2
  }
  pos.max(line.length())
}

///|
fn State::comment(self : State, line : String, start : Int32) -> Int32 {
  if find_from(line, start, "-->") is Some(close) {
    self.context = Base
    return close + 3
  }
  start.max(line.length())
}

///|
fn State::quoted(
  self : State,
  line : String,
  start : Int32,
  quote : UInt16,
) -> Int32 {
  let mut escaped = false
  for i in start.max(0)..<line.length() {
    if line[i] == quote && !escaped {
      self.context = Base
      return i + 1
    }
    escaped = !escaped && line[i] == '\\'
  }
  start.max(line.length())
}

///|
fn State::base_token(
  self : State,
  line : String,
  pos : Int32,
  current_start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?, Kind?) {
  let ch = line.get(pos)
  let next = match ch {
    Some(c) => pos + width(c)
    None if pos < 0 => pos + 1
    None => pos
  }
  match ch {
    Some('<') if line.get(next) == Some('!') => {
      let start = next + 1
      if line.get(start) == Some('-') {
        self.context = Comment
        let dashes = @lexer.take_while(line, start, c => c == '-')
        return (self.comment(line, dashes), Some("comment"), Some(Other))
      }
      let end = @lexer.take_while(line, start, @lexer.ascii_word)
      if end > start {
        return (end, Some("keyword"), Some(Declaration))
      }
      // An incomplete declaration keeps the previous token kind.
      return (start, None, None)
    }
    Some('<') if line.get(next) == Some('?') => {
      self.context = ProcessingInstruction
      return (next + 1, Some("meta"), Some(Other))
    }
    Some('#') if line.get(next) is Some(c) && @lexer.ascii_word(c) =>
      return (
        @lexer.take_while(line, next, @lexer.ascii_word),
        Some("atom"),
        Some(Tag),
      )
    Some('|') => return (next, Some("keyword"), Some(Other))
    Some('[') => return (next, None, Some(OpenBracket))
    Some(']') => return (next, None, Some(CloseBracket))
    Some('>') => return (next, None, Some(CloseAngle))
    Some('(' | ')' | '-' | '.' | ',' | '+' | '?') =>
      return (next, None, Some(Other))
    Some('\'' | '"' as q) => {
      self.context = Quoted(q)
      return (self.quoted(line, next, q), Some("string"), Some(Tag))
    }
    _ => ()
  }
  if next >= 0 && next < line.length() {
    let end = @lexer.take_while(line, next, c => {
      c is ('a'..<='z' | 'A'..<='Z' | '?' | '+' | '0'..<='9')
    })
    if end > next {
      let back_up = end > current_start && line[end - 1] is ('?' | '+')
      return (if back_up { end - 1 } else { end }, Some("tag"), Some(Tag))
    }
  }
  if ch is Some('%' | '*') {
    return (next, Some("number"), Some(Other))
  }
  let end = if next < 0 || next >= line.length() {
    next
  } else {
    @lexer.take_while(line, next, c => {
      @lexer.ascii_word(c) || c is ('\\' | '-' | '%' | '.' | '{' | ',')
    })
  }
  (end, None, Some(Unspecified))
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  token_start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let start = slice_index(line.length(), token_start)
  let (end, style, kind) = match self.context {
    Base => self.base_token(line, pos, start, width)
    ProcessingInstruction =>
      (self.processing_instruction(line, pos), Some("meta"), None)
    Comment => (self.comment(line, pos), Some("comment"), Some(Other))
    Quoted(q) => (self.quoted(line, pos, q), Some("string"), Some(Tag))
  }
  if kind is Some(k) {
    self.last.val = k
  }
  // The original stack only ever pushes "rule", so its depth is sufficient.
  let single = slice_index(line.length(), end) - start == 1
  if (single && line[start] == '[') ||
    self.last.val is (Declaration | OpenBracket) {
    self.depth += 1
  } else if (single && line[start] == ']') ||
    self.last.val is (CloseBracket | CloseAngle) {
    self.depth = (self.depth - 1).max(0)
  }
  (end, style)
}

///|
/// Suggest indentation in columns for the text that follows the cursor.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  let mut levels = self.depth
  let first = text_after.get(0)
  if first == Some(']') {
    levels -= 1
  } else if text_after.get(text_after.length() - 1) == Some('>') {
    let single = text_after.length() == 1
    let kind = self.last.val
    if first != Some('<') {
      match kind {
        Declaration => if single { levels -= 1 }
        CloseAngle if !single => ()
        Tag => if single { levels += if self.depth > 0 { -1 } else { 1 } }
        _ if single && self.depth > 0 => if kind is CloseAngle { levels -= 1 }
        _ => levels -= 1
      }
    }
    if kind is (Unspecified | CloseBracket) {
      levels -= 1
    }
  }
  self.base + levels * self.indent_unit
}

///|
/// Highlight a line, retaining multiline delimiters and declaration nesting.
///
/// ```mbt check
/// test {
///   let s = @dtd.State::new()
///   assert_eq(s.tokenize_line("<!ELEMENT")[0].style, Some("keyword"))
///   assert_eq(s.indent("name"), 2)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read(line, pos, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Return line-relative UTF-16 spans ending at scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@dtd.tokenize("<?xml\nversion?>")[1][0].style, Some("meta"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy this editor state, sharing the last token kind used for indentation.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, _ => 1)
}

///|
/// Start another document in this mode instance, sharing its last token kind.
pub fn State::new_document(self : State, base~ : Int32) -> State {
  {
    indent_unit: self.indent_unit,
    base,
    last: self.last,
    context: Base,
    depth: 0,
  }
}
