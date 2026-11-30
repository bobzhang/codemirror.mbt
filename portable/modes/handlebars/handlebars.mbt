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
  priv template : @lexer.Template[Tags]
}

///|
fn tags() -> Tags {
  { phase: Text, }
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
  { template: @lexer.Template::new(tags(), base?), }
}

///|
fn delimiter(line : String, pos : Int32, text : String) -> Int32 {
  line
  .unsafe_view(start=pos, end=line.length())
  .find(text)
  .map(i => pos + i)
  .unwrap_or(line.length())
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  self.template.tokenize_line(
    line,
    tab_size~,
    find_open=(line, pos) => delimiter(line, pos, "{{"),
    find_close=(line, pos) => {
      let begin = delimiter(line, pos, "}}")
      let len = if line.get(begin + 2) == Some('}') { 3 } else { 2 }
      (begin, (begin + len).min(line.length()))
    },
    new_inner=tags,
    read_inner=Tags::read,
  )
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

///|
/// Read the bare Handlebars tag mode as an embedded editor would. A new
/// physical line gets its own reader while the current tag phase survives.
pub fn tag_reader() -> (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?) {
  let tags : Tags = { phase: Text, }
  source => {
    let line = source.text
    let mut failed : (Int32, Int32)? = None
    (_, pos) => {
      let from = if pos < 0 {
        (line.length() + pos).max(0)
      } else {
        pos.min(line.length())
      }
      if tags.phase is Expression &&
        failed is Some((lo, hi)) &&
        lo <= from &&
        from < hi &&
        (from - lo) % 3 == 0 {
        return (pos + 1, None)
      }
      let (end, style) = tags.read(line[:], from)
      if style is None && end - from > 1 {
        // The complete run of parent paths has no following name. The bare
        // editor mode still emits a separate callback for every code unit.
        failed = Some((from, end))
        (pos + 1, None)
      } else if end == from && pos < line.length() {
        (pos + 1, style)
      } else {
        (pos + (end - from), style)
      }
    }
  }
}

///|
/// Preserve single-code-unit failed matches for hosts that interleave delimiters.
pub struct RawTags {
  priv tags : Tags
  // A known failed run contains only repeated "../" triples.
  priv mut failed : (Int32, String)?
}

///|
pub fn RawTags::new() -> RawTags {
  { tags: { phase: Text, }, failed: None, }
}

///|
pub fn RawTags::copy(self : RawTags) -> RawTags {
  { tags: { phase: self.tags.phase, }, failed: None, }
}

///|
pub fn RawTags::state_name(self : RawTags) -> String {
  match self.tags.phase {
    Text => "start"
    Expression => "handlebars"
    Raw => "handlebars_raw"
    DashComment => "dash_comment"
    Comment => "comment"
  }
}

///|
pub fn RawTags::read(
  self : RawTags,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  if self.tags.phase is Expression &&
    self.failed is Some((first, pattern)) &&
    first <= from &&
    from < first + pattern.length() &&
    (from - first) % 3 == 0 {
    let until = first + pattern.length()
    // An edit or a different multiplex slice can introduce an identifier
    // anywhere in the run, or extend the run. Recheck the text and its end.
    if until <= line.length() &&
      !(line.get(until) is Some(c) && ident(c)) &&
      !prefix(line[:], until, "../") &&
      line.unsafe_view(start=from, end=until).to_owned() ==
      pattern.unsafe_view(start=from - first, end=pattern.length()).to_owned() {
      return (pos + 1, None)
    }
  }
  let (end, style) = self.tags.read(line[:], from)
  let next = if style is None && end - from > 1 {
    self.failed = Some((from, "../".repeat((end - from) / 3)))
    pos + 1
  } else if end == from && pos < line.length() {
    pos + 1
  } else {
    pos + (end - from)
  }
  if next >= line.length() {
    self.failed = None
  }
  (next, style)
}
