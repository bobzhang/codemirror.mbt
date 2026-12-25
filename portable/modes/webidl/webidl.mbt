// Web IDL highlighting, following CodeMirror 5.

///|
let word_styles : Map[String, String] = {
  let styles = Map([])
  for
    (list, style) in [
      (builtin_array, "builtin"),
      (type_array, "variable-3"),
      (keyword_array, "keyword"),
      (atom_array, "atom"),
    ] {
    for w in list {
      styles[w] = style
    }
  }
  styles
}

///|
let definition_words : Array[String] = [
  "callback", "dictionary", "enum", "interface",
]

///|
struct State {
  mut in_comment : Bool
  mut type_as_name : Bool
  mut start_def : Bool
  mut end_def : Bool
}

///|
/// Start a Web IDL document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { in_comment: false, type_as_name: false, start_def: false, end_def: false, }
}

///|
fn slice_index(pos : Int32, len : Int32) -> Int32 {
  if pos < 0 {
    (len + pos).max(0)
  } else {
    pos.min(len)
  }
}

///|
fn starts(line : String, from : Int32, limit : Int32, word : String) -> Bool {
  word.length() <= limit - from &&
  line.unsafe_range_equal(start=from, word, other_start=0, len=word.length())
}

///|
fn starts_word(
  line : String,
  from : Int32,
  limit : Int32,
  word : String,
) -> Bool {
  if !starts(line, from, limit, word) {
    return false
  }
  let next = from + word.length()
  next == limit || !@lexer.ascii_word(line[next])
}

///|
fn type_followed_by_name_context(line : String, raw : Int32) -> Bool {
  let pos = @tokenizer.whitespace_end(line, slice_index(raw, line.length()))
  // The original next-token lookahead stops at its first ASCII word boundary.
  // The "=" capture is exactly one character only when a word follows directly.
  starts_word(line, pos, line.length(), "implements") ||
  (
    line.get(pos) == Some('=') &&
    line.get(pos + 1) is Some(c) &&
    @lexer.ascii_word(c)
  )
}

///|
fn id_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn number_len(line : String, from : Int32) -> Int32 {
  // An integer takes priority even when a fractional or exponent suffix follows.
  lexmatch line[from:] with longest {
    (re"^-?(?:0[Xx][0-9A-Fa-f]+|0[0-7]*|[1-9][0-9]*)" as n, after=_) =>
      n.length()
    (re"^-?[.][0-9]+(?:[Ee][+\-]?[0-9]+)?" as n, after=_) => n.length()
    _ => 0
  }
}

///|
fn State::scan(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let len = line.length()
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let start = slice_index(pos, len)
  if !self.in_comment && starts(line, start, slice_index(pos + 2, len), "//") {
    return (len, Some("comment"))
  }
  if self.in_comment || starts(line, start, len, "/*") {
    let mut end = if self.in_comment { start } else { start + 2 }
    while end < len {
      match line[end] {
        '\n' | '\r' | '\u{2028}' | '\u{2029}' => break
        '*' if line.get(end + 1) == Some('/') => {
          self.in_comment = false
          return (pos + (end + 2 - start), Some("comment"))
        }
        _ => end += 1
      }
    }
    if self.in_comment {
      return (len, Some("comment"))
    }
    self.in_comment = true
    return (pos + (end - start), Some("comment"))
  }
  let ch = line.get(start)
  if ch is Some('0'..<='9' | '-' | '.') {
    let n = number_len(line, start)
    if n > 0 {
      return (pos + n, Some("number"))
    }
  }
  if ch == Some('"') {
    let end = @lexer.take_while(line, start + 1, c => c != '"')
    if end < len {
      return (pos + (end + 1 - start), Some("string"))
    }
  }
  let initial = if ch == Some('_') { start + 1 } else { start }
  if line.get(initial) is Some(c) && id_start(c) {
    let word_end = @lexer.take_while(line, initial + 1, @lexer.ascii_word)
    let style = word_styles.get(line[start:word_end].to_owned())
    if self.start_def || self.end_def || style is None {
      let end = @lexer.take_while(line, word_end, c => {
        @lexer.ascii_word(c) || c == '-'
      })
      let raw_end = pos + (end - start)
      if self.start_def {
        return (raw_end, Some("def"))
      }
      if self.end_def &&
        line.get(@tokenizer.whitespace_end(line, end)) == Some(';') {
        self.end_def = false
        return (raw_end, Some("def"))
      }
      if style is None {
        return (raw_end, Some("variable"))
      }
    }
    if style is Some(style) {
      let after = pos + (word_end - start)
      if style == "variable-3" &&
        (self.type_as_name || type_followed_by_name_context(line, after)) {
        return (after, Some("builtin"))
      }
      return (after, Some(style))
    }
  }
  if ch is Some(':' | '<' | '=' | '>' | '?') {
    return (pos + 1, Some("operator"))
  }
  match line.get(pos) {
    Some(c) => (pos + width(c), None)
    None if pos < 0 => (pos + 1, None)
    None => (pos, None)
  }
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  token_start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let (end, style) = self.scan(line, pos, width)
  if style is Some(s) {
    let start = slice_index(token_start, line.length())
    let limit = slice_index(end, line.length())
    self.type_as_name = (limit - start == 1 && line.get(start) == Some(':')) ||
      (
        limit - start == "implements".length() &&
        starts(line, start, limit, "implements")
      )
    self.start_def = s == "keyword" &&
      definition_words.any(w => starts_word(line, start, limit, w))
    if s == "keyword" && starts_word(line, start, limit, "typedef") {
      self.end_def = true
    }
  }
  (end, style)
}

///|
/// Highlight a line while retaining comment and definition state, using
/// scalar-aligned UTF-16 offsets.
///
/// ```mbt check
/// test {
///   let s = @webidl.State::new()
///   assert_eq(s.tokenize_line("interface")[0].style, Some("keyword"))
///   assert_eq(s.tokenize_line("Example")[0].style, Some("def"))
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
/// Highlight a Web IDL document into line-relative tokens.
///
/// ```mbt check
/// test {
///   assert_eq(@webidl.tokenize("typedef long Alias;")[0][4].style, Some("def"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
