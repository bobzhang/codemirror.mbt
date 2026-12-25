///|
struct State {
  mut in_data_step : Bool
  mut in_proc : Bool
  mut in_macro : Bool
  mut nextword : Bool
  mut quote : UInt16?
  mut comment : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    in_data_step: false,
    in_proc: false,
    in_macro: false,
    nextword: false,
    quote: None,
    comment: false,
  }
}

///|
let longest_word : Int32 = words
  .keys()
  .fold(init=0, (n, word) => n.max(word.length()))

///|
priv struct Cursor {
  line : String
  mut pos : Int32
  space_miss : Ref[Bool]?
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  let c = self.line.get(self.pos)
  if self.pos < self.line.length() {
    self.pos += 1
  }
  c
}

///|
/// CodeMirror regexp matches read from string.slice(pos) and advance
/// the original cursor by the match length, even for a delegated signed offset.
fn Cursor::offset(self : Cursor) -> Int32 {
  if self.pos < 0 {
    (self.line.length() + self.pos).max(0)
  } else {
    self.pos.min(self.line.length())
  }
}

///|
fn Cursor::take(self : Cursor, pred : (UInt16) -> Bool) -> Unit {
  let at = self.offset()
  self.pos += @lexer.take_while(self.line, at, pred) - at
}

///|
fn Cursor::skip_to(self : Cursor, c : UInt16) -> Bool {
  if c == ' ' && self.space_miss is Some(miss) && miss.val {
    return false
  }
  let from = self.pos.clamp(min=0, max=self.line.length())
  if self.line.unsafe_view(start=from, end=self.line.length()).find_code_unit(c)
    is Some(delta) {
    self.pos = from + delta
    return true
  }
  if c == ' ' && self.space_miss is Some(miss) {
    miss.val = true
  }
  false
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn Cursor::number(self : Cursor, initial : UInt16) -> Unit {
  let line = self.line
  let start = self.offset()
  if initial == '0' {
    let end = match line.get(start) {
      Some('x' | 'X') =>
        @lexer.take_while(line, start + 1, c => {
          digit(c) || c is ('a'..<='f' | 'A'..<='F')
        })
      Some('0') => @lexer.take_while(line, start + 1, c => c is ('0'..<='7'))
      _ => start
    }
    if end - start >= 2 {
      self.pos += end - start
    }
    return
  }
  let mut end = @lexer.take_while(line, start, digit)
  if initial == '.' {
    if end == start {
      return
    }
  } else if line.get(end) == Some('.') {
    end = @lexer.take_while(line, end + 1, digit)
  }
  if line.get(end) is Some('e' | 'E') {
    let digits = if line.get(end + 1) is Some('+' | '-') {
      end + 2
    } else {
      end + 1
    }
    let exp = @lexer.take_while(line, digits, digit)
    if exp > digits {
      end = exp
    }
  }
  self.pos += end - start
}

///|
fn word_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('%' | '&' | ';')
}

///|
fn single_op(c : UInt16) -> Bool {
  c
  is ('='
  | '('
  | ':'
  | ')'
  | ','
  | '{'
  | '}'
  | '.'
  | '*'
  | '<'
  | '>'
  | '+'
  | '-'
  | '/'
  | '^'
  | '['
  | ']')
}

///|
fn text_operator(a : UInt16?, b : UInt16?) -> Bool {
  match (a, b) {
    (Some('e'), Some('q'))
    | (Some('l' | 'g'), Some('t' | 'e'))
    | (Some('i'), Some('n'))
    | (Some('n'), Some('e'))
    | (Some('o'), Some('r')) => true
    _ => false
  }
}

///|
fn State::read(
  self : State,
  cur : Cursor,
  start : Int32,
  at_indent : () -> Bool,
) -> String? {
  let line = cur.line
  if line.get(cur.pos) is Some(c) && @tokenizer.is_space(c) {
    cur.pos = @tokenizer.whitespace_end(line, cur.pos)
    return None
  }
  let first = cur.pos
  let ch = cur.next()
  let peek = line.get(cur.pos)
  if ch == Some('/') && peek == Some('*') {
    cur.pos += 1
    self.comment = true
    return Some("comment")
  }
  if self.comment {
    if ch == Some('*') && peek == Some('/') {
      cur.pos += 1
      self.comment = false
    } else if cur.skip_to('*') {
      cur.pos += 1
      if line.get(cur.pos) == Some('/') {
        cur.pos += 1
        self.comment = false
      }
    } else {
      cur.pos = line.length()
    }
    return Some("comment")
  }
  if ch == Some('*') && at_indent() {
    cur.pos = line.length()
    return Some("comment")
  }
  if self.quote is Some(q) {
    if ch == Some(q) {
      self.quote = None
    } else if cur.skip_to(q) {
      cur.pos += 1
      self.quote = None
    } else {
      cur.pos = line.length()
    }
    return Some("string")
  }
  if ch is Some(c) {
    if c is ('"' | '\'') {
      self.quote = Some(c)
      return Some("string")
    }
    if digit(c) || c == '.' {
      cur.number(c)
      return Some("number")
    }
    if (c is ('<' | '>' | '!') && peek == Some('=')) ||
      (c == '<' && peek == Some('>')) {
      cur.pos += 1
      return Some("operator")
    }
  }
  if text_operator(ch, peek) {
    cur.pos += 1
    if line.get(cur.pos) == Some(' ') {
      return Some("operator")
    }
  } else if ch is Some(c) && single_op(c) {
    return Some("operator")
  }
  // A textual operator that was not followed by a space has consumed its
  // second letter. SAS constructs the word from the first unit and the tail.
  let tail = cur.offset()
  let end = @lexer.take_while(line, tail, word_char)
  cur.pos += end - tail
  let rest = line.unsafe_view(start=tail, end~)
  if end > tail && (ch == Some('&') || rest.contains("&")) {
    return Some("variable")
  }
  if self.nextword {
    cur.take(@lexer.ascii_word)
    if line.get(cur.pos) == Some('.') {
      ignore(cur.skip_to(' '))
    }
    self.nextword = false
    return Some("variable-2")
  }
  let has_word = ch is Some(_) || end > tail
  // The SAS dictionary and statement delimiters are ASCII. U+212A is
  // the only other individual code unit that lowercases to an ASCII letter.
  let word = if end - tail > longest_word {
    ""
  } else {
    match ch {
      Some('K') => "k" + rest.to_owned().to_lower()
      Some(c) if c.to_int() <= 127 && tail == first + 1 =>
        line.unsafe_view(start=first, end~).to_owned().to_lower()
      Some(c) if c.to_int() <= 127 =>
        (line.unsafe_view(start=first, end=first + 1).to_owned() +
        rest.to_owned()).to_lower()
      None => rest.to_owned().to_lower()
      _ => ""
    }
  }
  let entry = if word.is_empty() { None } else { words.get(word) }
  if self.in_data_step {
    let at = cur.offset()
    if word == "run;" {
      self.in_data_step = false
      return Some("builtin")
    }
    if line.get(at) == Some('r') &&
      line.get(at + 1) == Some('u') &&
      line.get(at + 2) == Some('n') &&
      line.get(at + 3) is Some(c) &&
      @tokenizer.is_space(c) &&
      line.get(at + 4) == Some(';') {
      cur.pos += 5
      self.in_data_step = false
      return Some("builtin")
    }
    if has_word && cur.next() == Some('.') {
      return if line.get(cur.pos) is None ||
        (line.get(cur.pos) is Some(c) && @lexer.ascii_word(c)) {
        Some("variable-2")
      } else {
        Some("variable")
      }
    }
    if entry is Some((style, contexts)) &&
      (contexts.contains("inDataStep") || contexts.contains("ALL")) {
      if start < cur.pos {
        cur.pos = start
      }
      cur.pos = (cur.pos + word.length()).min(line.length())
      return Some(style)
    }
  }
  if self.in_proc {
    if word is ("run;" | "quit;") {
      self.in_proc = false
      return Some("builtin")
    }
    if entry is Some((style, ctx)) &&
      (ctx.contains("inProc") || ctx.contains("ALL")) {
      cur.take(@lexer.ascii_word)
      return Some(style)
    }
  }
  if self.in_macro {
    if word == "%mend" {
      if line.get(cur.pos) == Some(';') {
        cur.pos += 1
      }
      self.in_macro = false
      return Some("builtin")
    }
    if entry is Some((style, ctx)) &&
      (ctx.contains("inMacro") || ctx.contains("ALL")) {
      cur.take(@lexer.ascii_word)
      return Some(style)
    }
    return Some("atom")
  }
  guard entry is Some((style, ctx)) else { return None }
  cur.pos -= 1
  cur.take(@lexer.ascii_word)
  match word {
    "data" if line.get(cur.pos) != Some('=') => {
      self.in_data_step = true
      self.nextword = true
      return Some("builtin")
    }
    "proc" => {
      self.in_proc = true
      self.nextword = true
      return Some("builtin")
    }
    "%macro" => {
      self.in_macro = true
      self.nextword = true
      return Some("builtin")
    }
    "footnote" => {
      if line.get(cur.pos) is Some('1'..<='9') {
        cur.pos += 1
      }
      return Some("def")
    }
    _ => ()
  }
  if ctx.contains("ALL") ||
    (self.in_data_step && ctx.contains("inDataStep")) ||
    (self.in_proc && ctx.contains("inProc")) {
    Some(style)
  } else {
    None
  }
}

///|
/// Highlight a SAS line and retain its open string, comment, and statement state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let indent = @tokenizer.whitespace_end(line, 0)
  // Only this monotonically advancing standalone cursor can reuse a miss.
  let space_miss : Ref[Bool] = { val: false, }
  @lexer.spans_from_code_units(line, pos => {
    let cur : Cursor = { line, pos, space_miss: Some(space_miss), }
    let style = self.read(cur, pos, () => pos == indent)
    (cur.pos, style)
  })
}

///|
/// Highlight a SAS document with line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  at_indent : () -> Bool,
) -> (Int32, String?) {
  let cur : Cursor = { line, pos, space_miss: None, }
  let style = self.read(cur, start, at_indent)
  (cur.pos, style)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
