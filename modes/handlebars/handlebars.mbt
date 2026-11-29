///|
priv enum Phase {
  Text
  Expression
  Raw
  Comment
  DashComment
}

///|
priv struct Tags {
  mut phase : Phase
}

///|
fn prefix(line : StringView, pos : Int32, literal : String) -> Bool {
  if pos < 0 || pos + literal.length() > line.length() {
    return false
  }
  for i in 0..<literal.length() {
    if line[pos + i] != literal[i] {
      return false
    }
  }
  true
}

///|
fn ident(c : UInt16) -> Bool {
  c is ('A'..<='Z' | 'a'..<='z' | '_')
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\n' | '\r' | 0x2028 | 0x2029))
}

///|
fn skip(line : StringView, pos : Int32, accept : (UInt16) -> Bool) -> Int32 {
  for i = pos; i < line.length(); i = i + 1 {
    if !accept(line[i]) {
      break i
    }
  } nobreak {
    line.length()
  }
}

///|
fn string_end(line : StringView, pos : Int32, quote : UInt16) -> Int32 {
  for i = pos + 1; i < line.length(); {
    if line[i] == quote {
      return i + 1
    }
    if line[i] == '\\' {
      guard line.get(i + 1) is Some(c) && dot(c) else { return i }
      continue i + 2
    }
    continue i + 1
  } nobreak {
    line.length()
  }
}

///|
fn expression(line : StringView, pos : Int32) -> (Int32, String?) {
  let c = line[pos]
  if c is ('\'' | '"') {
    return (string_end(line, pos, c), Some("string"))
  }
  if c == '>' {
    return (pos + 1, Some("keyword"))
  }
  if c is ('#' | '/') && line.get(pos + 1) is Some(first) && ident(first) {
    return (skip(line, pos + 2, @lexer.ascii_word), Some("keyword"))
  }
  if (prefix(line, pos, "this") || prefix(line, pos, "else")) &&
    !(line.get(pos + 4) is Some(next) && @lexer.ascii_word(next)) {
    return (pos + 4, Some("keyword"))
  }
  if c is ('0'..<='9') {
    return (skip(line, pos + 1, c => c is ('0'..<='9')), Some("number"))
  }
  if c is ('=' | '~' | '@') {
    return (pos + 1, Some("atom"))
  }
  if prefix(line, pos, "true") {
    return (pos + 4, Some("atom"))
  }
  if prefix(line, pos, "false") {
    return (pos + 5, Some("atom"))
  }
  let mut name = pos
  while prefix(line, name, "../") {
    name += 3
  }
  if line.get(name) is Some(first) && ident(first) {
    return (
      skip(line, name + 1, c => @lexer.ascii_word(c) || c == '.'),
      Some("variable-2"),
    )
  }
  // Every suffix of an incomplete parent path reaches the same missing name.
  (name.max(pos + 1), None)
}

///|
fn Tags::read(self : Tags, line : StringView, pos : Int32) -> (Int32, String?) {
  guard pos < line.length() else { return (pos, None) }
  match self.phase {
    Text => {
      if !prefix(line, pos, "{{") {
        return (pos + 1, None)
      }
      if line.get(pos + 2) == Some('{') {
        self.phase = Raw
        (pos + 3, Some("tag"))
      } else if prefix(line, pos + 2, "!--") {
        self.phase = DashComment
        (pos + 5, Some("comment"))
      } else if line.get(pos + 2) == Some('!') {
        self.phase = Comment
        (pos + 3, Some("comment"))
      } else {
        self.phase = Expression
        (pos + 2, Some("tag"))
      }
    }
    Expression =>
      if prefix(line, pos, "}}") {
        self.phase = Text
        (pos + 2, Some("tag"))
      } else {
        expression(line, pos)
      }
    Raw =>
      if prefix(line, pos, "}}}") {
        self.phase = Text
        (pos + 3, Some("tag"))
      } else {
        (pos + 1, None)
      }
    Comment | DashComment => {
      let close = match self.phase {
        DashComment => "--}}"
        _ => "}}"
      }
      if prefix(line, pos, close) {
        self.phase = Text
        (pos + close.length(), Some("comment"))
      } else {
        (pos + 1, if dot(line[pos]) { Some("comment") } else { None })
      }
    }
  }
}

///|
pub struct State {
  priv tags : Tags
  priv base : ((@tokenizer.Line) -> (Int32) -> (Int32, String?))?
  priv mut inside : Bool
}

///|
/// Parse Handlebars tags alone, or multiplex them into the supplied base
/// language. The base factory accepts a bounded fragment of the physical
/// line and returns a token reader using fragment-relative UTF-16 offsets.
/// Keep the base state between fragments and lines. The same physical line
/// may reach the factory several times. The Line start and physical view
/// distinguish a continuation from a new line. Empty active base lines
/// reach the factory once. For example, pass a persistent HTMLMixed
/// state's line_reader method.
pub fn State::new(
  base? : (@tokenizer.Line) -> (Int32) -> (Int32, String?),
) -> State {
  { tags: { phase: Text, }, base, inside: false, }
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  guard self.base is Some(base) else {
    return @lexer.spans_from_code_units(line, pos => {
      self.tags.read(line[:], pos)
    })
  }
  let source = @tokenizer.Line::new(line, tab_size~)
  if line.is_empty() {
    // The active base still receives the physical blank line, even though
    // there is no token to request from its reader.
    if !self.inside {
      ignore(base(source))
    }
    return []
  }
  let mut outer : (Int32, (Int32) -> (Int32, String?))? = None
  let mut closing : (Int32, Int32)? = None
  @lexer.spans_from_code_units(line, pos => {
    if !self.inside {
      let (limit, read) = match outer {
        Some(pair) => pair
        None => {
          let open = line
            .unsafe_view(start=pos, end=line.length())
            .find("{{")
            .map(i => pos + i)
          let bound = open.unwrap_or(line.length())
          let reader = if pos == 0 && bound == line.length() {
            base(source)
          } else if bound > pos {
            let read = base(source.segment(pos, bound))
            offset => {
              let (end, style) = read(offset - pos)
              (end + pos, style)
            }
          } else {
            offset => (offset, None)
          }
          let pair = (bound, reader)
          outer = Some(pair)
          pair
        }
      }
      if pos < limit {
        return read(pos)
      }
      self.inside = true
      self.tags.phase = Text
      outer = None
      closing = None
      // parseDelimiters lets the inner mode consume its complete opening.
      return self.tags.read(line[:], pos)
    }
    let (begin, limit) = match closing {
      Some(pair) if pair.0 >= pos => pair
      _ => {
        let begin = line
          .unsafe_view(start=pos, end=line.length())
          .find("}}")
          .map(i => pos + i)
          .unwrap_or(line.length())
        let limit = if begin == line.length() {
          begin
        } else if line.get(begin + 2) == Some('}') {
          begin + 3
        } else {
          begin + 2
        }
        let pair = (begin, limit)
        closing = Some(pair)
        pair
      }
    }
    let (end, style) = self.tags.read(line.unsafe_view(start=0, end=limit), pos)
    if begin < line.length() && end == limit {
      self.inside = false
    }
    (end, style)
  })
}

///|
pub fn tokenize(
  text : String,
  base? : (@tokenizer.Line) -> (Int32) -> (Int32, String?),
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(base?)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
