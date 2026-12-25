///|
priv enum Phase {
  Base
  Comment
  Str(UInt16)
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start a Dylan document outside a comment or quoted literal.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, }
}

///|
fn index_at(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn literal(line : String, pos : Int32, text : String) -> Bool {
  let i = index_at(line, pos)
  let len = text.length()
  index_at(line, pos + len) - i == len &&
  line.unsafe_range_equal(start=i, text, other_start=0, len~)
}

///|
fn ascii_letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn symbol(c : UInt16) -> Bool {
  c
  is ('a'..<='z'
  | 'A'..<='Z'
  | '-'
  | '_'
  | '?'
  | '!'
  | '*'
  | '@'
  | '<'
  | '>'
  | '$'
  | '%')
}

///|
fn hash_atom(line : String, pos : Int32) -> Int32? {
  for w in ["f", "t", "all-keys", "include", "key", "next", "rest"] {
    if w.length() <= line.length() - pos &&
      line
      .unsafe_view(start=pos, end=pos + w.length())
      .equal_ignore_ascii_case(w) {
      return Some(w.length())
    }
  }
  None
}

///|
fn number_length(tail : StringView) -> Int32? {
  lexmatch tail with longest {
    (
      re"^[+\-]?(?:[0-9]*\.[0-9]*(?:[esdxESDX][+\-]?[0-9]+)?|[0-9]+(?:[esdxESDX][+\-]?[0-9]+)?)" as num,
      after=_,
    ) => Some(num.length())
    _ => None
  }
}

///|
priv struct SymbolRun {
  line : String
  start : Int32
  end : Int32
  last_angle : Int32
  last_star : Int32
}

///|
struct TokenReader {
  mut run : SymbolRun?
}

///|
#alias(new, pending_deprecated="Use `TokenReader(...)` instead")
pub fn TokenReader::TokenReader() -> TokenReader {
  { run: None, }
}

///|
#cfg(target="js")
const ConstantTimeStringIdentity : Bool = false

///|
#cfg(not(target="js"))
const ConstantTimeStringIdentity : Bool = true

///|
fn symbol_run(
  symbols : TokenReader,
  line : String,
  from : Int32,
  line_scoped : Bool,
) -> SymbolRun {
  if symbols.run is Some(cached) && cached.start <= from && from < cached.end {
    // JavaScript compares strings by value, including newly sliced multiplex
    // input. Bound that comparison by the cost of checking the remaining run.
    let remaining = cached.end - from
    if line_scoped ||
      (
        (ConstantTimeStringIdentity || remaining >= line.length() - remaining) &&
        physical_equal(cached.line, line)
      ) ||
      (
        cached.end <= line.length() &&
        !(line.get(cached.end) is Some(c) && symbol(c)) &&
        line[from:cached.end].to_owned() ==
        cached.line[from:cached.end].to_owned()
      ) {
      if !line_scoped {
        // A replacement line can share just the suffix. Keep only that interval.
        symbols.run = Some({ ..cached, line, start: from, })
      }
      return cached
    }
  }
  let end = @lexer.take_while(line, from, symbol)
  let view = line.unsafe_view(start=from, end~)
  let run : SymbolRun = {
    line,
    start: from,
    end,
    last_angle: view.rev_find_code_unit('>').map(i => from + i).unwrap_or(-1),
    last_star: view.rev_find_code_unit('*').map(i => from + i).unwrap_or(-1),
  }
  symbols.run = Some(run)
  run
}

///|
fn State::string(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == q && !escaped {
      self.phase = Base
      return (i + 1, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  self.phase = if escaped { Str(q) } else { Base }
  (line.length().max(pos), Some("string"))
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  // Dylan's original mode measures nested markers separately on each line.
  let mut prev : UInt16? = None
  let mut nested = 0
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == '/' && prev == Some('*') {
      if nested == 0 {
        self.phase = Base
        return (i + 1, Some("comment"))
      }
      nested -= 1
    } else if c == '*' && prev == Some('/') {
      nested += 1
    }
    prev = Some(c)
  }
  self.phase = Comment
  (line.length().max(pos), Some("comment"))
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  symbols : TokenReader,
  line_scoped : Bool,
) -> (Int32, String?) {
  let len = line.length()
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Str(q) => return self.string(line, pos, q)
    Comment => return self.comment(line, pos)
    Base => ()
  }
  let mut raw = pos
  match ch {
    Some('"' | '\'' as q) => return self.string(line, pos + 1, q)
    Some('/') if line.get(pos + 1) == Some('*') =>
      return self.comment(line, pos + 2)
    Some('/') if line.get(pos + 1) == Some('/') => return (len, Some("comment"))
    Some('+' | '-' | '0'..<='9' | '.') =>
      if number_length(line[pos:]) is Some(n) {
        return (pos + n, Some("number"))
      }
    Some('#') => {
      let i = pos + 1
      match line.get(i) {
        Some('"') => return self.string(line, i + 1, '"')
        Some('b') =>
          return (
            @lexer.take_while(line, i + 1, c => c is ('0' | '1')),
            Some("number"),
          )
        Some('x') =>
          return (
            @lexer.take_while(line, i + 1, c => {
              c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
            }),
            Some("number"),
          )
        Some('o') =>
          return (
            @lexer.take_while(line, i + 1, c => c is ('0'..<='7')),
            Some("number"),
          )
        Some('#') => return (i + 1, Some("punctuation"))
        Some('[' | '(') => return (i + 1, Some("bracket"))
        _ =>
          if hash_atom(line, i) is Some(n) {
            return (i + n, Some("atom"))
          } else {
            return (
              @lexer.take_while(line, i, c => c == '-' || ascii_letter(c)),
              Some("error"),
            )
          }
      }
    }
    Some('~') => {
      let end = if line.get(pos + 1) == Some('=') {
        if line.get(pos + 2) == Some('=') {
          pos + 3
        } else {
          pos + 2
        }
      } else {
        pos + 1
      }
      return (end, Some("operator"))
    }
    Some(':') => {
      raw += 1
      if line.get(raw) == Some('=') {
        return (raw + 1, Some("operator"))
      }
      if line.get(raw) == Some(':') {
        return (raw + 1, Some("punctuation"))
      }
    }
    Some('[' | ']' | '(' | ')' | '{' | '}') => return (pos + 1, Some("bracket"))
    Some(',') => return (pos + 1, Some("punctuation"))
    _ => if literal(line, pos, "end") { return (pos + 3, Some("keyword")) }
  }
  let i = index_at(line, raw)
  if line.get(i) is Some(c) && symbol(c) {
    let run = symbol_run(symbols, line, i, line_scoped)
    let delta = raw - i
    if line.get(run.end) == Some(':') {
      return (delta + run.end + 1, Some("atom"))
    }
    if c == '<' && run.last_angle >= i + 2 {
      return (delta + run.last_angle + 1, Some("tag"))
    }
    if c == '*' && run.last_star >= i + 2 {
      return (delta + run.last_star + 1, Some("variable-2"))
    }
    if c == '$' && run.end > i + 1 {
      return (delta + run.end, Some("variable-3"))
    }
    if (run.end - i > 5 && literal(line, i, "with-")) ||
      (run.end - i > 8 && literal(line, i, "without-")) {
      return (delta + run.end, Some("keyword"))
    }
  }
  let op = if ch == Some(':') { line.get(raw) } else { ch }
  if op is Some(c) && "+-*/^=<>&|".contains_code_unit(c) {
    return (if raw < len { raw + 1 } else { raw }, Some("operator"))
  }
  if literal(line, raw, "define") {
    return (raw + 6, Some("def"))
  }
  let after = if raw >= 0 && raw < len {
    @lexer.take_while(line, raw, c => @lexer.ascii_word(c) || c == '-')
  } else {
    raw
  }
  let from = index_at(line, start)
  let end = index_at(line, after)
  if from < end {
    if end - from <= longest_word &&
      !line[from].is_trailing_surrogate() &&
      !line[end - 1].is_leading_surrogate() {
      if style_lookup.get(line[from:end].to_owned()) is Some(k) {
        return (after, Some(k))
      }
    }
    if symbol(line[from]) {
      return (after, Some("variable"))
    }
  }
  (if after < len { after + 1 } else { after }, Some("variable-2"))
}

///|
/// Tokenize one source line, keeping comment and continued-string state.
/// The editor and standalone API both highlight named `with-` and `without-`
/// macros as keywords, retaining the MoonBit editor style. The pinned JavaScript
/// implementation recognizes the same span and gives it no style.
/// Spans enclose whole Unicode scalars and use half-open UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(@dylan.State::new().tokenize_line("<class>")[0].style, Some("tag"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let symbols = TokenReader::new()
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, symbols, true)
  })
}

///|
/// Highlight a Dylan document by line, preserving blank lines.
///
/// ```mbt check
/// test {
///   assert_eq(@dylan.tokenize("define\r\n")[1], [])
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw token, keeping lookahead local to its input stream.
pub fn TokenReader::read_token(
  self : TokenReader,
  state : State,
  line : String,
  pos : Int32,
  start : Int32,
  whitespace~ : Bool,
) -> (Int32, String?) {
  if whitespace {
    self.run = None
    return (pos, None)
  }
  let (end, style) = state.read(line, pos, start, self, false)
  if self.run is Some(run) &&
    (end >= run.end || end < run.start || line.length() != run.line.length()) {
    self.run = None
  }
  (end, style)
}
