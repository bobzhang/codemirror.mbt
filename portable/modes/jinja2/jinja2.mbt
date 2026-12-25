///|
let keywords : Set[String] = Set::from_array([
  "and", "as", "block", "endblock", "by", "cycle", "debug", "else", "elif", "extends",
  "filter", "endfilter", "firstof", "do", "for", "endfor", "if", "endif", "ifchanged",
  "endifchanged", "ifequal", "endifequal", "ifnotequal", "set", "raw", "endraw",
  "endifnotequal", "in", "include", "load", "not", "now", "or", "parsed", "regroup",
  "reversed", "spaceless", "call", "endcall", "macro", "endmacro", "endspaceless",
  "ssi", "templatetag", "openblock", "closeblock", "openvariable", "closevariable",
  "without", "context", "openbrace", "closebrace", "opencomment", "closecomment",
  "widthratio", "url", "with", "endwith", "get_current_language", "trans", "endtrans",
  "noop", "blocktrans", "endblocktrans", "get_available_languages", "get_current_language_bidi",
  "pluralize", "autoescape", "endautoescape",
])

///|
priv enum Tag {
  Statement
  Expression
  Line
}

///|
struct State {
  mut comment : Bool
  mut tag : Tag?
  mut value_after : Bool
  mut quote : UInt16?
  mut parens : Int32
  mut brackets : Int32
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    comment: false,
    tag: None,
    value_after: false,
    quote: None,
    parens: 0,
    brackets: 0,
  }
}

///|
fn raw_next(line : String, pos : Int32) -> Int32 {
  if pos < line.length() {
    pos + 1
  } else {
    pos
  }
}

///|
fn slice_from(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn value(line : String, pos : Int32, keyword~ : Bool) -> (Int32, String)? {
  let from = slice_from(line, pos)
  guard line.get(from) is Some(c) else { return None }
  if c is ('0'..<='9') {
    let first = if line.get(from + 1) is Some('+' | '-' | '*' | '/') &&
      line.get(from + 2) is Some('0'..<='9') {
      from + 2
    } else {
      from
    }
    let digits = @lexer.take_while(line, first + 1, c => c is ('0'..<='9'))
    let end = if line.get(digits) == Some('.') &&
      line.get(digits + 1) is Some('0'..<='9') {
      @lexer.take_while(line, digits + 2, c => c is ('0'..<='9'))
    } else {
      digits
    }
    return Some((pos + (end - from), "number"))
  }
  guard c is ('a'..<='z') && (keyword || c is ('t' | 'f')) else { return None }
  let end = @lexer.take_while(line, from + 1, @lexer.ascii_word)
  let word = line.unsafe_view(start=from, end~).to_owned()
  if keyword && keywords.contains(word) {
    Some((pos + (end - from), "keyword"))
  } else if word is ("true" | "false") {
    Some((pos + (end - from), "atom"))
  } else {
    None
  }
}

///|
fn State::comment_end(self : State, line : String, pos : Int32) -> Int32 {
  let from = pos.max(0).min(line.length())
  if line.unsafe_view(start=from, end=line.length()).find("#}") is Some(offset) {
    self.comment = false
    @lexer.take_while(line, from + offset + 2, c => c is ('#' | '}'))
  } else {
    line.length()
  }
}

///|
fn State::inside(
  self : State,
  line : String,
  pos : Int32,
  tag : Tag,
  origin : Int32,
  column : () -> Int32,
) -> (Int32, String?) {
  if self.value_after {
    self.value_after = false
    if value(line, pos, keyword=false) is Some((end, style)) {
      return (end, Some(style))
    }
  }
  let c = line.get(pos)
  if self.quote is Some(q) {
    if c == Some(q) {
      self.quote = None
    }
    return (raw_next(line, pos), Some("string"))
  }
  if c is Some('\'' | '"') {
    self.quote = c
    return (pos + 1, Some("string"))
  }
  match c {
    Some(')') if self.parens > 0 => {
      self.parens -= 1
      return (pos + 1, Some("variable"))
    }
    Some('(') => {
      self.parens += 1
      return (pos + 1, Some("variable"))
    }
    Some(']') if self.brackets > 0 => {
      self.brackets -= 1
      return (pos + 1, Some("variable"))
    }
    Some('[') => {
      self.brackets += 1
      return (pos + 1, Some("variable"))
    }
    _ => ()
  }
  let mut i = pos
  if !(tag is Line) {
    if c == Some('-') {
      i += 1
    }
    let closing : UInt16 = if tag is Expression { '}' } else { '%' }
    let at = slice_from(line, i)
    if line.get(at) == Some(closing) &&
      line.get(at + 1) == Some('}') &&
      slice_from(line, i + 2) - at == 2 {
      self.tag = None
      return (i + 2, Some("tag"))
    }
  }
  match line.get(slice_from(line, i)) {
    Some(
      '+'
      | '-'
      | '*'
      | '&'
      | '%'
      | '='
      | '<'
      | '>'
      | '!'
      | '?'
      | '|'
      | '~'
      | '^',
    ) => {
      self.value_after = true
      return (i + 1, Some("operator"))
    }
    Some(':' | '[' | '(' | '{') => {
      self.value_after = true
      return (i + 1, Some("variable"))
    }
    _ => ()
  }
  // The editor column query updates its stream cache even in expression tags.
  if column() == 1 &&
    tag is Line &&
    value(line, i, keyword=true) is Some((end, "keyword")) {
    return (end, Some("keyword"))
  }
  let space = line.get(i) == Some(' ')
  if space || i == origin {
    if space {
      i += 1
    }
    if value(line, i, keyword=true) is Some((end, style)) {
      return (end, Some(style))
    }
    if i == origin {
      i = raw_next(line, i)
    }
  } else {
    i = raw_next(line, i)
  }
  (i, Some("variable"))
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  origin : Int32,
  column : () -> Int32,
) -> (Int32, String?) {
  let (end, style) = if self.comment {
    (self.comment_end(line, pos), Some("comment"))
  } else if self.tag is Some(t) {
    self.inside(line, pos, t, origin, column)
  } else if line.get(pos) == Some('{') {
    match line.get(pos + 1) {
      Some('#') => {
        self.comment = true
        (self.comment_end(line, pos + 2), Some("comment"))
      }
      Some('{' | '%' as t) => {
        self.tag = Some(if t == '{' { Expression } else { Statement })
        self.parens = 0
        self.brackets = 0
        (
          if line.get(pos + 2) == Some('-') {
            pos + 3
          } else {
            pos + 2
          },
          Some("tag"),
        )
      }
      _ => (raw_next(line, pos + 1), None)
    }
  } else if line.get(pos) == Some('#') {
    if line.get(pos + 1) == Some('#') {
      (line.length(), Some("comment"))
    } else if pos + 1 < line.length() {
      self.tag = Some(Line)
      self.parens = 0
      self.brackets = 0
      (pos + 1, Some("tag"))
    } else {
      (pos + 1, None)
    }
  } else {
    (raw_next(line, pos), None)
  }
  if end >= line.length() &&
    self.tag is Some(Line) &&
    self.quote is None &&
    self.parens == 0 &&
    self.brackets == 0 {
    self.tag = None
  }
  (end, style)
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, 0, () => source.column(pos))
  })
}

///|
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}
