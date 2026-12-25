///|
priv enum Phase {
  Start
  Key
  Heregex
  Doc(String, Bool)
  Quoted(UInt16)
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start a LiveScript source document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Start, }
}

///|
fn letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\r' | '\n' | '\u2028' | '\u2029')
}

///|
fn dot_end(line : String, i : Int32) -> Int32 {
  @lexer.take_while(line, i, c => !line_break(c))
}

///|
fn at(line : String, i : Int32, s : String) -> Bool {
  i >= 0 &&
  s.length() <= line.length() - i &&
  line.unsafe_range_equal(start=i, s, other_start=0, len=s.length())
}

///|
fn id_char(c : UInt16) -> Bool {
  (@lexer.ascii_word(c) || c == '$' || c is (0xaa..<=0xffdc)) &&
  !@tokenizer.is_space(c)
}

///|
fn id_end(line : String, i : Int32) -> Int32 {
  guard line.get(i) is Some(c) && !(c is ('0'..<='9')) && id_char(c) else {
    return i
  }
  for j = i + 1; j < line.length(); {
    if id_char(line[j]) {
      continue j + 1
    }
    if line[j] == '-' && line.get(j + 1) is Some(n) && letter(n) {
      continue j + 2
    }
    break j
  } nobreak {
    line.length()
  }
}

///|
fn label_colon(line : String, i : Int32) -> Bool {
  line.get(i) == Some(':') && !(line.get(i + 1) is Some(':' | '='))
}

///|
fn word_ends(line : String, i : Int32) -> Bool {
  if line.get(i) is Some(c) && (c == '$' || @lexer.ascii_word(c)) {
    return false
  }
  if line.get(i) == Some('-') && line.get(i + 1) is Some(c) && letter(c) {
    return false
  }
  !label_colon(line, @tokenizer.whitespace_end(line, i))
}

///|
fn reserved(line : String, i : Int32) -> (Int32, String)? {
  guard line.get(i) is Some(c) && letter(c) else { return None }
  let end = @lexer.take_while(line, i + 1, @lexer.ascii_word)
  let word = line[i:end]
  guard word_style(word) is Some(k) else { return None }
  if word == "typeof" && line.get(end) == Some('!') && word_ends(line, end + 1) {
    return Some((end + 1, k))
  }
  if word is ("import" | "for") {
    let extra = if word == "import" { "all" } else { "own" }
    let p = @tokenizer.whitespace_end(line, end)
    if p > end && at(line, p, extra) && word_ends(line, p + 3) {
      return Some((p + 3, k))
    }
  }
  if word_ends(line, end) {
    Some((end, k))
  } else {
    None
  }
}

///|
fn hex(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
fn alnum(c : UInt16) -> Bool {
  letter(c) || c is ('0'..<='9')
}

///|
fn numeric(line : String, i : Int32) -> Int32 {
  if at(line, i, "0x") && line.get(i + 2) is Some(c) && hex(c) {
    return @lexer.take_while(line, i + 3, c => hex(c) || c == '_')
  }
  let mut radix = i + 1
  let mut base = line[i].to_int() - 48
  if line.get(radix) is Some('0'..<='9' as c) {
    base = base * 10 + c.to_int() - 48
    radix += 1
  }
  if line[i] != '0' &&
    base >= 2 &&
    base <= 36 &&
    line.get(radix) == Some('r') &&
    line.get(radix + 1) is Some(c) &&
    alnum(c) {
    return @lexer.take_while(line, radix + 2, c => alnum(c) || c == '_')
  }
  let digit = (c : UInt16) => c is ('0'..<='9' | '_')
  let mut end = @lexer.take_while(line, i + 1, digit)
  if line.get(end) == Some('.') && line.get(end + 1) is Some('0'..<='9') {
    end = @lexer.take_while(line, end + 2, digit)
  }
  if line.get(end) == Some('e') {
    let p = end + (if line.get(end + 1) is Some('+' | '-') { 2 } else { 1 })
    if line.get(p) is Some('0'..<='9') {
      end = @lexer.take_while(line, p + 1, digit)
    }
  }
  @lexer.take_while(line, end, c => @lexer.ascii_word(c) || c == '$')
}

///|
fn flags(line : String, i : Int32, here : Bool) -> Int32 {
  for j = i; j < line.length() && j - i < 4; j = j + 1 {
    if !(line[j] is ('g' | 'i' | 'm' | 'y' | '$')) && !(here && line[j] == '?') {
      break j
    }
  } nobreak {
    (i + 4).min(line.length())
  }
}

///|
priv struct LineSearch {
  mut no_heregex_before : Int32
  mut no_quote_before : Int32
}

///|
priv struct FailedRegexp {
  line : String
  first : Int32
  end : Int32
}

///|
struct TokenReader {
  mut range : FailedRegexp?
}

///|
#alias(new, pending_deprecated="Use `TokenReader(...)` instead")
pub fn TokenReader::TokenReader() -> TokenReader {
  { range: None, }
}

///|
// Find an unescaped delimiter. Bounded windows avoid searching beyond an
// invalid escape on each new raw editor callback.
fn raw_delimited_end(
  line : String,
  i : Int32,
  delimiter : UInt16,
  stop_at_lf : Bool,
) -> (Int32, Bool) {
  for j = i, width = 32; j < line.length(); {
    let limit = j + width.min(line.length() - j)
    let part = line.unsafe_view(start=j, end=limit)
    let escaped = part.find_code_unit('\\').unwrap_or(width)
    let close = part.find_code_unit(delimiter).unwrap_or(width)
    let lf = if stop_at_lf {
      part.find_code_unit('\n').unwrap_or(width)
    } else {
      width
    }
    if close < escaped && close < lf {
      return (j + close + 1, true)
    }
    if lf < escaped {
      return (j + lf + 1, false)
    }
    if escaped < width {
      let next = j + escaped + 1
      guard line.get(next) is Some(c) && !line_break(c) else {
        return ((next + 1).min(line.length()), false)
      }
      continue next + 1, 32
    }
    let remaining = line.length() - limit
    continue limit,
      if width < remaining - width {
        width * 2
      } else {
        remaining
      }
  }
  (line.length(), false)
}

///|
// From a '[' already examined by a failed regexp, a fresh class scan must
// also fail. It ignores slashes until the next unescaped ']', where both
// scans resume outside a class. Newlines and invalid escapes fail in both
// states. This also covers many separate short classes in a division chain.
fn TokenReader::failed(self : TokenReader, first : Int32) -> Bool {
  self.range is Some(r) && first > r.first && first < r.end
}

///|
fn regexp_end(line : String, i : Int32, classes : TokenReader) -> Int32? {
  let end = for j = i + 1; j < line.length(); {
    match line[j] {
      '\n' => break j + 1
      '\\' => {
        guard line.get(j + 1) is Some(n) && !line_break(n) else {
          break (j + 2).min(line.length())
        }
        continue j + 2
      }
      '[' => {
        if classes.failed(j + 1) {
          return None
        }
        let (end, closed) = raw_delimited_end(line, j + 1, ']', true)
        if !closed {
          break end
        }
        continue end
      }
      '/' => return Some(flags(line, j + 1, false))
      _ => continue j + 1
    }
  } nobreak {
    line.length()
  }
  if end - i >= 32 {
    classes.range = Some({ line, first: i + 1, end, })
  }
  None
}

///|
fn State::start(
  self : State,
  line : String,
  i : Int32,
  classes : TokenReader,
) -> (Int32, String) {
  if at(line, i, "/*") {
    self.phase = Doc("*/", true)
    return (i + 2, "comment doc")
  }
  if line.get(i) == Some('#') {
    return (dot_end(line, i + 1), "comment")
  }
  if reserved(line, i) is Some(r) {
    return r
  }
  let id = id_end(line, i)
  if id > i {
    let after = @tokenizer.whitespace_end(line, id)
    return if label_colon(line, after) {
      (after + 1, "identifier")
    } else {
      (id, "variable")
    }
  }
  match line.get(i) {
    None => (i, "error")
    Some(c) if @tokenizer.is_space(c) => {
      let end = @tokenizer.whitespace_end(line, i)
      if line.get(end) == Some('?') {
        (end + 1, "keyword operator")
      } else {
        (end, "text")
      }
    }
    Some('.') if at(line, i, "...") => (i + 3, "keyword operator")
    Some('@') => {
      self.phase = Key
      (@lexer.take_while(line, i + 1, c => c == '@'), "keyword variable")
    }
    Some('.') if at(line, i, "..") => {
      self.phase = Key
      (i + 2, "keyword variable")
    }
    Some(':') if at(line, i, "::") => {
      self.phase = Key
      (i + 2, "keyword variable")
    }
    Some('.') => {
      self.phase = Key
      (@tokenizer.whitespace_end(line, i + 1), "keyword operator")
    }
    Some('\\') if line.get(i + 1) is Some(n) && !@tokenizer.is_space(n) =>
      (
        @lexer.take_while(line, i + 2, c => {
          !@tokenizer.is_space(c) && !(c is (',' | ';' | ')' | '}' | ']'))
        }),
        "string",
      )
    Some('\'' | '"' as q) if line.get(i + 1) == Some(q) &&
      line.get(i + 2) == Some(q) => {
      self.phase = Doc(if q == '\'' { "'''" } else { "\"\"\"" }, false)
      (i + 3, "string doc")
    }
    Some('\'' | '"' | '`' as q) => {
      self.phase = Quoted(q)
      (i + 1, "string")
    }
    Some('<') if at(line, i, "<[") => {
      self.phase = Doc("]>", false)
      (i + 2, "string")
    }
    Some('/') if at(line, i, "//") => {
      self.phase = Heregex
      (i + 2, "string regex")
    }
    Some('/') =>
      match regexp_end(line, i, classes) {
        Some(end) => {
          self.phase = Key
          (end, "string regex")
        }
        None =>
          (
            @lexer.take_while(line, i + 1, c => !@tokenizer.is_space(c)),
            "keyword operator",
          )
      }
    Some('0'..<='9') => (numeric(line, i), "constant numeric")
    Some('(' | '[' | '{') => (i + 1, "lparen")
    Some(')' | ']' | '}') => {
      self.phase = Key
      (i + 1, "rparen")
    }
    _ =>
      (
        @lexer.take_while(line, i + 1, c => !@tokenizer.is_space(c)),
        "keyword operator",
      )
  }
}

///|
fn doc_end(line : String, i : Int32, close : String) -> (Int32, Bool) {
  for j = i; j < line.length(); j = j + 1 {
    if line_break(line[j]) {
      return (j, false)
    }
    if line[j] == close[0] && at(line, j, close) {
      return (j + close.length(), true)
    }
  }
  (line.length(), false)
}

///|
// The raw editor may replace its input between callbacks. Search increasing
// bounded windows so a delimiter beyond a line break never forces a scan of
// the rest of the document, while long ordinary chunks use string primitives.
fn raw_here_end(line : String, i : Int32) -> Int32? {
  for start = i, width = 32; start < line.length(); {
    let end = start + width.min(line.length() - start)
    let window = line.unsafe_view(start~, end~)
    let pair = window.find("//").map(p => start + p)
    let limit = pair.unwrap_or(end)
    let before = line.unsafe_view(start~, end=limit)
    if before.find_code_unit('\n') is Some(_) ||
      before.find_code_unit('\r') is Some(_) ||
      before.find_code_unit('\u2028') is Some(_) ||
      before.find_code_unit('\u2029') is Some(_) {
      return None
    }
    if pair is Some(n) {
      return Some(n + 2)
    }
    if line[end - 1] == '/' && line.get(end) == Some('/') {
      return Some(end + 1)
    }
    let remaining = line.length() - end
    continue end, if width < remaining - width { width * 2 } else { remaining }
  }
  None
}

///|
fn here_end(line : String, i : Int32, cache : LineSearch?) -> Int32? {
  if cache is Some(c) && i < c.no_heregex_before {
    return None
  }
  if cache is None {
    return raw_here_end(line, i)
  }
  let (end, closed) = doc_end(line, i, "//")
  if closed {
    Some(end)
  } else {
    if cache is Some(c) {
      c.no_heregex_before = end + 1
    }
    None
  }
}

///|
fn quote_end(
  line : String,
  i : Int32,
  quote : UInt16,
  cache : LineSearch?,
) -> Int32? {
  if cache is Some(c) && i < c.no_quote_before {
    return None
  }
  if cache is None {
    let (end, closed) = raw_delimited_end(line, i, quote, false)
    return if closed { Some(end) } else { None }
  }
  for j = i; j < line.length(); {
    if line[j] == quote {
      return Some(j + 1)
    }
    if line[j] == '\\' {
      if line.get(j + 1) is Some(c) && !line_break(c) {
        continue j + 2
      }
      if cache is Some(c) {
        c.no_quote_before = j + 1
      }
      return None
    }
    continue j + 1
  }
  if cache is Some(c) {
    c.no_quote_before = line.length()
  }
  None
}

///|
fn fill(line : String, i : Int32, k : String) -> (Int32, String) {
  let end = dot_end(line, i)
  if end > i {
    (end, k)
  } else {
    ((i + 1).min(line.length()), "error")
  }
}

///|
fn State::read(
  self : State,
  line : String,
  i : Int32,
  search : LineSearch?,
  classes : TokenReader,
) -> (Int32, String) {
  match self.phase {
    Start => self.start(line, i, classes)
    Key => {
      if line.get(i) is Some('.' | '?' | '@' | '!') {
        return (
          @lexer.take_while(line, i + 1, c => c is ('.' | '?' | '@' | '!')),
          "keyword operator",
        )
      }
      let id = id_end(line, i)
      self.phase = Start
      if id > i {
        (id, "identifier")
      } else {
        self.start(line, i, classes)
      }
    }
    Doc(close, comment) => {
      let style = if comment { "comment doc" } else { "string" }
      let (end, closed) = doc_end(line, i, close)
      if closed {
        self.phase = if comment { Start } else { Key }
      }
      if end > i {
        (end, style)
      } else {
        ((i + 1).min(line.length()), "error")
      }
    }
    Quoted(q) =>
      match quote_end(line, i, q, search) {
        Some(end) => {
          self.phase = Key
          (end, "string")
        }
        None => fill(line, i, "string")
      }
    Heregex => {
      if here_end(line, i, search) is Some(end) {
        self.phase = Start
        return (flags(line, end, true), "string regex")
      }
      let ws = @tokenizer.whitespace_end(line, i)
      if at(line, ws, "#{") {
        return (ws + 2, "string regex")
      }
      if ws > i {
        return (
          if line.get(ws) == Some('#') {
            dot_end(line, ws + 1)
          } else {
            ws
          },
          "comment regex",
        )
      }
      if i < line.length() {
        (
          @lexer.take_while(line, i + 1, c => !@tokenizer.is_space(c)),
          "string regex",
        )
      } else {
        (i, "error")
      }
    }
  }
}

///|
/// Tokenize one line, preserving strings, comments, key access and heregexps.
/// Spans use half-open UTF-16 offsets aligned to Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @livescript.State::new().tokenize_line("yes")[0].style,
///     Some("constant language"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let missing : LineSearch = { no_quote_before: 0, no_heregex_before: 0, }
  let classes = TokenReader::new()
  @lexer.spans_from_code_units(line, pos => {
    let (end, style) = self.read(line, pos, Some(missing), classes)
    (end, Some(style))
  })
}

///|
/// Highlight a LiveScript document, keeping blank and trailing lines.
///
/// ```mbt check
/// test {
///   assert_eq(@livescript.tokenize("x\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw token, keeping regexp lookahead local to its input stream.
pub fn TokenReader::read_token(
  self : TokenReader,
  state : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String) {
  if self.range is Some(r) && !physical_equal(r.line, line) {
    self.range = None
  }
  let (next, style) = if pos != start {
    (pos, "")
  } else {
    let i = if pos < 0 {
      (line.length() + pos).max(0)
    } else {
      pos.min(line.length())
    }
    let (end, style) = state.read(line, i, None, self)
    (
      if end > i {
        pos + (end - i)
      } else if pos < line.length() {
        pos + 1
      } else {
        pos
      },
      style,
    )
  }
  if self.range is Some(r) && next >= r.end {
    self.range = None
  }
  (next, style)
}
