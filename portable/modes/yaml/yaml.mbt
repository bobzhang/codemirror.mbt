// YAML highlighting follows CodeMirror 5's mode/yaml/yaml.js.

///|
struct State {
  editor_key_search : Ref[KeySearch?]
  mut pair : Bool
  mut pair_start : Bool
  mut key_col : Int32
  mut inline_pairs : Int32
  mut inline_list : Int32
  mut literal : Bool
  mut escaped : Bool
}

///|
/// Start highlighting a YAML document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    editor_key_search: { val: None, },
    pair: false,
    pair_start: false,
    key_col: 0,
    inline_pairs: 0,
    inline_list: 0,
    literal: false,
    escaped: false,
  }
}

///|
// Plain scalar fallback emits one token at a time. Remember the two runs a
// key probe crosses so following tokens can reuse the same lookahead.
priv struct KeySearch {
  line : StringView
  mut space_start : Int32
  mut space_end : Int32
  mut delimiter_start : Int32
  mut delimiter_end : Int32
}

///|
fn key_end(cache : Ref[KeySearch?], line : StringView, start : Int32) -> Int32? {
  let scan = match cache.val {
    Some(scan) if scan.line.start_offset() == line.start_offset() &&
      scan.line.length() == line.length() &&
      physical_equal(scan.line.data(), line.data()) => scan
    _ => {
      let scan = {
        line,
        space_start: -1,
        space_end: -1,
        delimiter_start: -1,
        delimiter_end: -1,
      }
      cache.val = Some(scan)
      scan
    }
  }
  let first = if start >= scan.space_start && start <= scan.space_end {
    scan.space_end
  } else if line.get(start) is Some(c) && @tokenizer.is_space(c) {
    scan.space_start = start
    scan.space_end = @lexer.take_while_view(line, start, @tokenizer.is_space)
    scan.space_end
  } else {
    start
  }
  guard line.get(first) is Some(c) && c != '#' else { return None }
  let rest = match c {
    ','
    | '['
    | ']'
    | '{'
    | '}'
    | '&'
    | '*'
    | '!'
    | '|'
    | '>'
    | '\''
    | '"'
    | '%'
    | '@'
    | '`' => {
      guard line.get(first + 1) is Some(next) &&
        !@tokenizer.is_space(next) &&
        !(next is ('\'' | '"' | ':')) else {
        return None
      }
      first + 2
    }
    _ => first + 1
  }
  // Both a hash and a colon terminate the candidate, even when the rest of
  // the line contains no valid key separator.
  if rest < scan.delimiter_start || rest > scan.delimiter_end {
    scan.delimiter_start = rest
    scan.delimiter_end = @lexer.take_while_view(line, rest, c => {
      c != '#' && c != ':'
    })
  }
  let end = scan.delimiter_end
  if line.get(end) == Some(':') &&
    (end + 1 == line.length() || @tokenizer.is_space(line[end + 1])) {
    Some(end)
  } else {
    None
  }
}

///|
fn reference_end(line : StringView, first : Int32) -> Int32? {
  let mut end = first + 1
  let mut word_end = end
  while line.get(end) is Some(c) {
    if @lexer.ascii_word(c) {
      word_end = end + 1
    } else if !(c is ('.' | '-')) {
      break
    }
    end += 1
  }
  if word_end > first + 1 {
    Some(word_end)
  } else {
    None
  }
}

///|
fn number_end(line : StringView, first : Int32, inline : Bool) -> Int32? {
  let start = if line.get(first) == Some('-') { first + 1 } else { first }
  let mut end = start
  let mut last_comma = None
  while line.get(end) is Some('0'..<='9' | '.' | ',' as c) {
    if c == ',' && end > start {
      last_comma = Some(end)
    }
    end += 1
  }
  guard end > start else { return None }
  if line.get(end) is Some(c) && @tokenizer.is_space(c) {
    end += 1
  }
  if inline {
    // A comma can be part of the number or the separator in the lookahead.
    if line.get(end) is Some(',' | '}') {
      Some(end)
    } else {
      last_comma
    }
  } else if end == line.length() {
    Some(end)
  } else {
    None
  }
}

///|
fn keyword(line : StringView, pos : Int32) -> Bool {
  guard (line.length() - pos) is (2..<=5) &&
    line[pos] is ('a'..<='z' | 'A'..<='Z') else {
    return false
  }
  let word = line[pos:]
  ["true", "false", "yes", "no", "on", "off"].any(k => {
    word.equal_ignore_ascii_case(k)
  })
}

///|
/// Read an editor token with its current virtual line start and indentation.
pub fn State::read_code_unit(
  self : State,
  line : StringView,
  pos : Int32,
  sol : Bool,
  indentation : () -> Int32,
) -> (Int32, String?) {
  let token = self.read_token(line, pos, sol, indentation, _ => 1)
  if token.0 >= line.length() {
    self.editor_key_search.val = None
  }
  token
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, editor_key_search: { val: None, }, }
}

///|
fn State::read_token(
  self : State,
  line : StringView,
  pos : Int32,
  sol : Bool,
  indentation : () -> Int32,
  width : (UInt16) -> Int32,
  reader_cache? : Ref[KeySearch?],
) -> (Int32, String?) {
  // Embedded modes may back up before offset zero. StringStream.match reads
  // a suffix from the end in that case, while peek/next use the raw cursor.
  let start = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  let ch = line.get(pos)
  let esc = self.escaped
  self.escaped = false
  if ch == Some('#') &&
    (pos == 0 || (line.get(pos - 1) is Some(c) && @tokenizer.is_space(c))) {
    return (line.length(), Some("comment"))
  }
  let first = line.get(start)
  if first is Some('\'' | '"' as quote) {
    // CodeMirror's quoted-string pattern consumes up to the first matching
    // quote, including when a backslash immediately precedes it.
    let close = @lexer.take_while_view(line, start + 1, c => c != quote)
    let end = if close < line.length() { close + 1 } else { close }
    return (pos + (end - start), Some("string"))
  }
  if self.literal {
    if indentation() > self.key_col {
      return (line.length(), Some("string"))
    }
    self.literal = false
  }
  if sol {
    self.pair = false
    self.pair_start = false
    self.key_col = 0
    if first is Some('-' | '.') &&
      line.get(start + 1) == first &&
      line.get(start + 2) == first {
      return (pos + 3, Some("def"))
    }
    let nonspace = @lexer.take_while_view(line, start, @tokenizer.is_space)
    if line.get(nonspace) == Some('-') {
      let end = @lexer.take_while_view(line, nonspace + 1, @tokenizer.is_space)
      if end > nonspace + 1 {
        return (pos + (end - start), Some("meta"))
      }
    }
  }
  if first is Some('{' | '}' | '[' | ']') {
    match ch {
      Some('{') => self.inline_pairs += 1
      Some('}') => self.inline_pairs -= 1
      Some('[') => self.inline_list += 1
      _ => self.inline_list -= 1
    }
    return (pos + 1, Some("meta"))
  }
  if ch == Some(',') && !esc {
    if self.inline_list > 0 {
      return (pos + 1, Some("meta"))
    }
    if self.inline_pairs > 0 {
      self.pair = false
      self.pair_start = false
      self.key_col = 0
      return (pos + 1, Some("meta"))
    }
  }
  if self.pair_start {
    let nonspace = @lexer.take_while_view(line, start, @tokenizer.is_space)
    match line.get(nonspace) {
      Some('|' | '>') => {
        self.literal = true
        let end = @lexer.take_while_view(
          line,
          nonspace + 1,
          @tokenizer.is_space,
        )
        return (pos + (end - start), Some("meta"))
      }
      Some('&' | '*') =>
        if reference_end(line, nonspace) is Some(end) {
          return (pos + (end - start), Some("variable-2"))
        }
      Some('-' | '0'..<='9' | '.' | ',') =>
        if self.inline_pairs >= 0 &&
          number_end(line, nonspace, self.inline_pairs > 0) is Some(end) {
          return (pos + (end - start), Some("number"))
        }
      _ =>
        if keyword(line, start) {
          return (pos + (line.length() - start), Some("keyword"))
        }
    }
  }
  if !self.pair {
    if key_end(reader_cache.unwrap_or(self.editor_key_search), line, start)
      is Some(end) {
      self.pair = true
      self.key_col = indentation()
      return (pos + (end - start), Some("atom"))
    }
  } else if first == Some(':') {
    self.pair_start = true
    let end = @lexer.take_while_view(line, start + 1, @tokenizer.is_space)
    return (pos + (end - start), Some("meta"))
  }
  self.pair_start = false
  self.escaped = ch == Some('\\')
  let end = match ch {
    Some(c) => pos + width(c)
    None if pos < 0 => pos + 1
    None => pos
  }
  (end, None)
}

///|
fn indentation(line : String, tab_size : Int32) -> Int32 {
  let mut column = 0
  for i in 0..<@tokenizer.whitespace_end(line, 0) {
    column += if line[i] == '\t' { tab_size - column % tab_size } else { 1 }
  }
  column
}

///|
/// Highlight a line, keeping the flow-collection and block-scalar state for the next line.
/// Offsets count UTF-16 code units and span endpoints fall on Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   let state = @yaml.State::new()
///   assert_eq(state.tokenize_line("body: |")[2].style, Some("meta"))
///   assert_eq(state.tokenize_line("  Hello")[0].style, Some("string"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let size = if tab_size == 0 { 8 } else { tab_size }
  let column = indentation(line, size)
  let text = line[:]
  let key_search : Ref[KeySearch?] = { val: None, }
  @tokenizer.spans(line, pos => {
    self.read_token(
      text,
      pos,
      pos == 0,
      () => column,
      @tokenizer.scalar_width,
      reader_cache=key_search,
    )
  }).collect()
}

///|
/// Tokenize a YAML document into line-relative UTF-16 spans. Tabs use eight columns by default.
///
/// ```mbt check
/// test {
///   assert_eq(@yaml.tokenize("answer: 42\r\n")[0][2].style, Some("number"))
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

///|
/// Read one YAML editor token with fragment-relative UTF-16 offsets and
/// access to the physical prefix through the visible end.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  let key_search : Ref[KeySearch?] = { val: None, }
  @lexer.absolute_line_reader(source, (line, offset) => {
    let origin = source.start + offset
    (_, pos) => {
      self.read_token(
        line,
        pos,
        pos == origin,
        () => source.indentation(),
        _ => 1,
        reader_cache=key_search,
      )
    }
  })
}
