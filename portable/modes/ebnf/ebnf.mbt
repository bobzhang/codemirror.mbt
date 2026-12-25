///|
priv enum Phase {
  Base
  Quoted(UInt16)
  Comment(UInt16)
  CharacterClass
}

///|
priv struct Grammar {
  mut phase : Phase
  mut braced : Int32
}

///|
fn Grammar::new() -> Grammar {
  { phase: Base, braced: 0, }
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn at(line : String, pos : Int32, text : String) -> Bool {
  let from = slice_index(line, pos)
  let end = slice_index(line, pos + text.length())
  end - from == text.length() &&
  line.unsafe_range_equal(text, start=from, other_start=0, len=text.length())
}

///|
fn alpha(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn Grammar::read(
  self : Grammar,
  line : String,
  pos : Int32,
  nested : ((Int32) -> (Int32, String?, StringView))?,
) -> (Int32, String?) {
  let mut i = pos
  if self.phase is Base {
    if line.get(i) is Some('"' | '\'' as quote) {
      i += 1
      self.phase = Quoted(quote)
    } else if at(line, i, "/*") {
      i += 2
      self.phase = Comment('/')
    } else if at(line, i, "(*") {
      i += 2
      self.phase = Comment(')')
    }
  }
  match self.phase {
    Quoted(quote) => {
      while i < line.length() {
        if line.get(i) == Some(quote) {
          self.phase = Base
          i += 1
          break
        } else if line.get(i) == Some('\\') {
          i = (i + 2).min(line.length())
        } else {
          let from = slice_index(line, i)
          // The source's dot can fail at an initial U+2028/U+2029. Consume
          // that code unit as ordinary string content to guarantee progress.
          let end = @lexer.take_while(line, (from + 1).min(line.length()), c => {
            !(c is ('\\' | '"' | '\''))
          })
          i += (end - from).max(1)
        }
      }
      return (i, Some("property string"))
    }
    Comment(closer) => {
      let term = if closer == '/' { "*/" } else { "*)" }
      while i < line.length() {
        if at(line, i, term) {
          self.phase = Base
          i += 2
          break
        }
        let from = slice_index(line, i)
        let text = line.unsafe_view(
          start=(from + 1).min(line.length()),
          end=line.length(),
        )
        let end = text.start_offset() +
          text.find_code_unit('*').unwrap_or(text.length())
        i += (end - from).max(1)
      }
      return (i, Some("comment"))
    }
    CharacterClass => {
      while i < line.length() {
        let from = slice_index(line, i)
        let end = @lexer.take_while(line, from, c => !(c is (']' | '\\')))
        if from == end {
          self.phase = Base
          break
        }
        i += end - from
      }
      return (i, Some("operator"))
    }
    Base => ()
  }
  let c = line.get(pos)
  if nested is Some(read) && (self.braced != 0 || c == Some('{')) {
    let (end, child_style, text) = read(pos)
    let mut style = child_style
    if style is (None | Some("")) {
      for i in 0..<text.length() {
        let c = text[i]
        if c == '{' {
          if self.braced == 0 {
            style = Some("matchingbracket")
          }
          self.braced += 1
        } else if c == '}' {
          self.braced -= 1
          if self.braced == 0 {
            style = Some("matchingbracket")
          }
        }
      }
    }
    return (end, style)
  }
  let from = slice_index(line, pos)
  match c {
    Some('[') => {
      self.phase = CharacterClass
      return (pos + 1, Some("bracket"))
    }
    Some(':' | '|' | ';') => return (pos + 1, Some("operator"))
    Some('%') => {
      if at(line, pos, "%%") {
        return (pos + 2, Some("header"))
      }
      let end = @lexer.take_while(line, pos + 1, alpha)
      if end > pos + 1 {
        return (end, Some("keyword"))
      }
      if at(line, pos, "%}") {
        return (pos + 2, Some("matchingbracket"))
      }
    }
    Some('/') => {
      let end = @lexer.take_while(line, pos + 1, alpha)
      if end > pos + 1 {
        return (end, Some("keyword"))
      }
      // The source switch falls through to the single-character atom.
      return (pos + 1, Some("atom"))
    }
    Some('\\' | '.' | '*' | '-' | '+' | '^') => return (pos + 1, Some("atom"))
    Some('$') => {
      if at(line, pos, "$$") {
        return (pos + 2, Some("builtin"))
      }
      let end = @lexer.take_while(line, pos + 1, c => c is ('0'..<='9'))
      if end > pos + 1 {
        return (end, Some("variable-3"))
      }
    }
    Some('<') if at(line, pos, "<<") => {
      let end = @lexer.take_while(line, pos + 2, c => alpha(c) || c == '_')
      if end > pos + 2 && at(line, end, ">>") {
        return (end + 2, Some("builtin"))
      }
    }
    _ => ()
  }
  if at(line, pos, "//") {
    return (line.length(), Some("comment"))
  }
  if at(line, pos, "return") {
    return (pos + 6, Some("operator"))
  }
  if line.get(from) is Some(first) && (alpha(first) || first == '_') {
    let stop = @lexer.take_while(line, from + 1, @lexer.ascii_word)
    let end = pos + (stop - from)
    let next = slice_index(line, end)
    let style = if line.get(next) is Some('(' | '.') {
      "variable"
    } else if line.get(@tokenizer.whitespace_end(line, next)) is Some(':' | '=') {
      "def"
    } else {
      "variable-2"
    }
    return (end, Some(style))
  }
  if c is Some(']' | '(' | ')') {
    return (pos + 1, Some("bracket"))
  }
  if c is Some(unit) && @tokenizer.is_space(unit) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  (if pos < line.length() { pos + 1 } else { pos }, None)
}

///|
/// A child language supplies one token reader for an immutable source line
/// with its visual columns. Retain the child's state across line-reader calls.
pub type BracesMode = (@tokenizer.Line) -> (Int32) -> (Int32, String?)

///|
struct State {
  grammar : Grammar
  braces_mode : BracesMode?
}

///|
/// Start an EBNF grammar, optionally delegating brace actions to a child mode.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(braces_mode? : BracesMode) -> State {
  { grammar: Grammar::new(), braces_mode, }
}

///|
/// Tokenize one line into scalar-aligned UTF-16 spans.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let mut child : ((Int32) -> (Int32, String?))? = None
  let nested = self.braces_mode.map(factory => {
    pos => {
      let read = match child {
        Some(f) => f
        None => {
          let f = factory(@tokenizer.Line::new(line, tab_size~))
          child = Some(f)
          f
        }
      }
      let (end, style) = read(pos)
      (end, style, @lexer.token_view(line[:], pos, end))
    }
  })
  @lexer.spans_from_code_units(line, pos => {
    // The editor's read_token permits up to ten zero-width state transitions,
    // including those in an embedded mode, before requiring progress.
    for _ in 0..<10 {
      let token = self.grammar.read(line, pos, nested)
      if token.0 != pos {
        break token
      }
    } nobreak {
      abort("EBNF mode failed to advance stream")
    }
  })
}

///|
/// Tokenize a complete EBNF grammar.
pub fn tokenize(
  text : String,
  braces_mode? : BracesMode,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(braces_mode?)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Copy the EBNF grammar at the current token. Supply the reader for this
/// branch explicitly so its embedded language can keep independent state.
pub fn State::copy(self : State, braces_mode~ : BracesMode?) -> State {
  { grammar: { ..self.grammar, }, braces_mode, }
}

///|
/// Read one EBNF token. An active braces mode supplies its new cursor, style
/// and exact token text so the grammar can track nested braces.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  nested? : (Int32) -> (Int32, String?, StringView),
) -> (Int32, String?) {
  self.grammar.read(line, pos, nested)
}
