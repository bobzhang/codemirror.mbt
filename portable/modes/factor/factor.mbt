///|
priv enum Phase {
  Start
  Vocabulary
  StringLiteral
  StringBlock
  TripleString
  Stack
}

///|
struct State {
  mut phase : Phase
  // The grouped simple-mode rules return their captures on subsequent calls.
  pending : Array[(Int32, String?)]
  // A USING: transition can consume only the prefix of a nonspace word.
  mut word_hint : (String, Int32, Int32)?
}

///|
/// Start a Factor document outside a definition, vocabulary or string.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Start, pending: [], word_hint: None, }
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\r' | '\n' | 0x2028 | 0x2029)
}

///|
fn dot_end(line : String, from : Int32) -> Int32 {
  let n = line.length()
  let first = from + (n - from).min(32)
  for i in from..<first {
    if line_break(line[i]) {
      return i
    }
  }
  // Bounded UTF-16 searches handle long line comments without scanning
  // past later short comments and line separators.
  for pos = first, size = 128; pos < n; {
    let limit = pos + (n - pos).min(size)
    let mut stop = limit
    for c in [('\n' : UInt16), '\r', 0x2028, 0x2029] {
      if line.unsafe_view(start=pos, end=stop).find_code_unit(c) is Some(offset) {
        stop = pos + offset
      }
    }
    if stop < limit {
      return stop
    }
    continue limit, (size * 2).min(32768)
  } nobreak {
    n
  }
}

///|
fn nonspace_end(line : String, from : Int32) -> Int32 {
  @lexer.take_while(line, from, c => !@tokenizer.is_space(c))
}

///|
fn digits(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, from : Int32) -> Int32? {
  if line.get(from) == Some('0') {
    let valid = match line.get(from + 1) {
      Some('x') => Some(c => digits(c) || c == ',' || c is ('a'..<='f'))
      Some('b') => Some(c => c is ('0' | '1' | ','))
      Some('o') => Some(c => c is ('0'..<='7'))
      _ => None
    }
    if valid is Some(f) {
      let end = @lexer.take_while(line, from + 2, f)
      if end > from + 2 {
        return Some(end)
      }
    }
  }
  let start = if line.get(from) == Some('-') { from + 1 } else { from }
  guard line.get(start) is Some(c) && digits(c) else { return None }
  let n = @lexer.take_while(line, start + 1, digits)
  // The reference decimal rule has an unescaped, optional dot and requires
  // whitespace after the match. It can therefore swallow one separating space.
  if line.get(n) is Some(c) && !line_break(c) {
    let end = @lexer.take_while(line, n + 1, digits)
    if line.get(end) is Some(c) && @tokenizer.is_space(c) {
      return Some(end)
    }
  }
  if line.get(n) is Some(c) && @tokenizer.is_space(c) {
    Some(n)
  } else {
    None
  }
}

///|
fn literal(line : String, pos : Int32, text : String) -> Bool {
  pos + text.length() <= line.length() &&
  line.unsafe_view(start=pos, end=pos + text.length()) == text[:]
}

///|
fn State::quoted(
  self : State,
  line : String,
  from : Int32,
  triple : Bool,
) -> Int32 {
  // The closing rule can cross a line separator as literal content, but a
  // backslash cannot escape one. The fallback .* stops at the first separator.
  let mut first_break = line.length()
  // After the upstream fallback stops at a separator, a second failed
  // closing match would return zero. Consume the whole failed fragment then.
  let at_break = line.get(from) is Some(c) && line_break(c)
  for i = from; i < line.length(); {
    let c = line[i]
    if line_break(c) {
      first_break = first_break.min(i)
    }
    if c == '"' && (!triple || literal(line, i, "\"\"\"")) {
      self.phase = Start
      return i + (if triple { 3 } else { 1 })
    }
    if c == '\\' && i + 1 < line.length() {
      if line_break(line[i + 1]) {
        return if at_break { i + 1 } else { first_break.min(i + 1) }
      }
      continue i + 2
    }
    continue i + 1
  } nobreak {
    if at_break {
      line.length()
    } else {
      first_break
    }
  }
}

///|
fn State::definition(
  self : State,
  line : String,
  from : Int32,
  first : Int32,
) -> Bool {
  let ws = @tokenizer.whitespace_end(line, first)
  if ws == first || ws == line.length() {
    return false
  }
  let arg = nonspace_end(line, ws)
  let head = line.unsafe_view(start=from, end=first)
  let sig = head is ("GENERIC" | ":" | "::")
  if sig || head == "M:" {
    let gap = @tokenizer.whitespace_end(line, arg)
    if gap > arg && gap < line.length() {
      if sig && line[gap] == '(' {
        self.pending.push((ws - first, None))
        self.pending.push((arg - ws, Some("def")))
        self.pending.push((gap - arg, None))
        self.pending.push((1, Some("bracket")))
        self.phase = Stack
        return true
      }
      if head == "M:" {
        self.pending.push((ws - first, None))
        self.pending.push((arg - ws, Some("def")))
        self.pending.push((gap - arg, None))
        self.pending.push((nonspace_end(line, gap) - gap, Some("tag")))
        return true
      }
    }
  }
  if head is ("USE:" | "IN:") || (first > from + 1 && line[first - 1] == ':') {
    self.pending.push((ws - first, None))
    let style = if head is ("USE:" | "IN:") { "tag" } else { "def" }
    self.pending.push((arg - ws, Some(style)))
    return true
  }
  false
}

///|
fn State::word_end(
  self : State,
  line : String,
  from : Int32,
  immutable_line~ : Bool,
) -> Int32 {
  if self.word_hint is Some((previous, start, stop)) &&
    start <= from &&
    from < stop {
    // An editor may shorten or replace its stream between tokens. Validate
    // only the remaining word and its terminator, including the old EOF.
    // Compare the sliced strings: StringView equality first compares both
    // entire backing strings on JS, including text beyond the word.
    if immutable_line ||
      (
        stop <= line.length() &&
        line.get(stop) == previous.get(stop) &&
        line.unsafe_view(start=from, end=stop).to_owned() ==
        previous.unsafe_view(start=from, end=stop).to_owned()
      ) {
      self.word_hint = Some((line, from, stop))
      return stop
    }
  }
  let stop = @lexer.take_while(line, from, c => {
    c != '"' && !@tokenizer.is_space(c)
  })
  self.word_hint = if stop > from + 6 &&
    literal(line, from, "USING:") &&
    line.get(stop) != Some('"') {
    Some((line, from, stop))
  } else {
    None
  }
  stop
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  immutable_line~ : Bool,
) -> (Int32, String?) {
  if !self.pending.is_empty() {
    let (length, style) = self.pending.remove(0)
    return (pos + length, style)
  }
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  let delta = pos - from
  let c = line.get(from)
  match self.phase {
    StringBlock | StringLiteral | TripleString => {
      if self.phase is StringBlock && c == Some(';') {
        self.phase = Start
        return (pos + 1, Some("keyword"))
      }
      let end = match self.phase {
        StringLiteral => self.quoted(line, from, false)
        TripleString => self.quoted(line, from, true)
        _ => dot_end(line, from)
      }
      // An empty .* match at a Unicode line separator would stall the editor.
      return (
        if end == from && c is Some(unit) && line_break(unit) {
          pos + 1
        } else {
          delta + end
        },
        Some("string"),
      )
    }
    Stack if c == Some(')') => {
      self.phase = Start
      return (pos + 1, Some("bracket"))
    }
    Stack if literal(line, from, "--") => return (pos + 2, Some("bracket"))
    Vocabulary if c == Some(';') => {
      self.phase = Start
      return (pos + 1, Some("keyword"))
    }
    _ => ()
  }
  if c is Some(v) && @tokenizer.is_space(v) {
    return (delta + @tokenizer.whitespace_end(line, from), None)
  }
  guard c is Some(unit) else {
    return (if pos < line.length() { pos + 1 } else { pos }, None)
  }
  if self.phase is Stack {
    return (delta + nonspace_end(line, from), Some("meta"))
  }
  if self.phase is Vocabulary {
    return (delta + nonspace_end(line, from), Some("tag"))
  }
  if unit == '!' || literal(line, from, "#!") {
    return (delta + dot_end(line, from + 1), Some("comment"))
  }
  if literal(line, from, "\"\"\"") {
    self.phase = TripleString
    return (pos + 3, Some("string"))
  }
  if literal(line, from, "STRING:") &&
    line.get(from + 7) is Some(v) &&
    @tokenizer.is_space(v) {
    self.pending.push((1, None))
    self.phase = StringBlock
    return (pos + 7, Some("keyword"))
  }
  let word_end = self.word_end(line, from, immutable_line~)
  if line.get(word_end) == Some('"') {
    self.phase = StringLiteral
    return (delta + word_end + 1, Some("string"))
  }
  if (digits(unit) || unit == '-') && number_end(line, from) is Some(end) {
    return (delta + end, Some("number"))
  }
  if literal(line, from, "USING:") {
    self.phase = Vocabulary
    return (pos + 6, Some("keyword"))
  }
  if (line[word_end - 1] == ':' || literal(line, from, "GENERIC")) &&
    self.definition(line, from, word_end) {
    return (delta + word_end, Some("keyword"))
  }
  let word = line.unsafe_view(start=from, end=word_end)
  let last = line[word_end - 1]
  let style = if last is ('[' | '{') ||
    word
    is (";"
    | "\\"
    | "t"
    | "f"
    | "if"
    | "loop"
    | "while"
    | "until"
    | "do"
    | "PRIVATE>"
    | "<PRIVATE"
    | "."
    | "]"
    | "}") {
    "keyword"
  } else if word.length() > 1 &&
    (last is (')' | '>' | '.' | '*' | '?') || unit is (')' | '>' | '<')) {
    "builtin"
  } else if word.length() == 1 &&
    unit is ('+' | '-' | '=' | '/' | '*' | '<' | '>') {
    "keyword"
  } else {
    "variable"
  }
  (delta + word_end, Some(style))
}

///|
/// Tokenize an incremental Factor line with whole-scalar UTF-16 spans.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  self.word_hint = None
  let spans = @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, immutable_line=true)
  })
  self.word_hint = None
  spans
}

///|
/// Tokenize a Factor document into line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, pending: self.pending.copy(), word_hint: None, }
}

///|
/// Read one token from an editor line which may be replaced between callbacks.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, immutable_line=false)
}

///|
/// Name of the current Factor tokenizer state, as used by embedded modes.
pub fn State::phase_name(self : State) -> String {
  match self.phase {
    Start => "start"
    Vocabulary => "vocabulary"
    StringLiteral => "string"
    StringBlock => "string2"
    TripleString => "string3"
    Stack => "stack"
  }
}
