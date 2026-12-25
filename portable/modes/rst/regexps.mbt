// RST rules operate on UTF-16 units, including when an editor starts a token
// inside a surrogate pair. Each successful rule returns its exclusive end.

///|
priv struct Cursor {
  line : String
  origin : Int32
  mut start : Int32
  mut pos : Int32
  names : Names
}

///|
priv struct NameRun {
  line : String
  start : Int32
  end : Int32
  colon : Int32
  underscore : Int32
}

///|
struct Names {
  immutable : Bool
  mut run : NameRun?
}

///|
/// Create a cache for a host stream whose text can change between callbacks.
#alias(new, pending_deprecated="Use `Names(...)` instead")
pub fn Names::Names() -> Names {
  { immutable: false, run: None, }
}

///|
// Both reference types use the rightmost delimiter following an alphanumeric
// in the same unquoted name. Every later letter in this run sees the same
// suffix candidates, and can test its own lower bound in constant time.
fn Names::scan(self : Names, line : String, start : Int32) -> NameRun {
  if self.run is Some(old) &&
    start >= old.start &&
    start < old.end &&
    (self.immutable || physical_equal(line, old.line)) {
    return old
  }
  let mut colon = -1
  let mut underscore = -1
  let mut j = start + 1
  while j < line.length() && name_unit(line[j], false) {
    if name_end_char(line[j - 1]) {
      match line[j] {
        ':' => colon = j
        '_' => underscore = j
        _ => ()
      }
    }
    j += 1
  }
  let run = { line, start, end: j, colon, underscore, }
  self.run = if self.immutable || j - start >= 32 { Some(run) } else { None }
  run
}

///|
fn slice_index(line : String, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
}

///|
fn literal(line : String, i : Int32, text : String) -> Bool {
  i >= 0 &&
  text.length() <= line.length() - i &&
  line.unsafe_range_equal(start=i, text, other_start=0, len=text.length())
}

///|
fn Cursor::current_starts(s : Cursor, text : String) -> Bool {
  let a = slice_index(s.line, s.start)
  slice_index(s.line, s.pos) - a >= text.length() && literal(s.line, a, text)
}

///|
fn Cursor::sol(s : Cursor) -> Bool {
  s.pos == s.origin
}

///|
fn Cursor::eol(s : Cursor) -> Bool {
  s.pos >= s.line.length()
}

///|
fn Cursor::next(s : Cursor) -> UInt16? {
  if s.pos >= s.line.length() {
    return None
  }
  let c = s.line.get(s.pos).unwrap_or(0)
  s.pos += 1
  Some(c)
}

///|
fn Cursor::eat_space(s : Cursor) -> Bool {
  let i = s.pos
  if i >= 0 && i < s.line.length() {
    s.pos = @tokenizer.whitespace_end(s.line, i)
  }
  s.pos > i
}

///|
fn Cursor::skip_to_end(s : Cursor) -> Unit {
  s.pos = s.line.length()
}

///|
priv enum Pattern {
  Strong
  Emphasis
  Literal
  Number
  Positive
  Negative
  Uri
  NonWordOrEnd
  Examples
  Explicit
  Section
  RolePre
  RoleSuf
  Role
  SubstitutionRef
  FootnoteRef
  CitationRef
  LinkRef2
  Verbatim
  Substitution
  Directive
  Link
  Footnote
  Citation
  Tail
  Name
  Text2
  SubstitutionText
  SubstitutionSepa
  SubstitutionName
  SubstitutionTail
  DirectiveName
  DirectiveTail
  LinkHead
  LinkName
  LinkTail
  Colon
  ColonTick
  Tick
  TickColon
  Underscores
  TickUnderscore
  LatexLine
  PythonLine
}

///|
fn alpha(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn name_end_char(c : UInt16) -> Bool {
  alpha(c) || c is ('0'..<='9')
}

///|
fn name_unit(c : UInt16, quoted : Bool) -> Bool {
  alpha(c) ||
  c == '_' ||
  c is ('!'..<='?') ||
  (quoted && @tokenizer.is_space(c))
}

///|
// Unquoted names may themselves contain ':', '_', and other punctuation.
// Try valid name endings from longest to shortest before accepting a suffix.
fn named(
  line : String,
  i : Int32,
  allow_quoted : Bool,
  suffix : (Int32) -> Int32?,
) -> Int32? {
  let quoted = allow_quoted && line.get(i) == Some('`')
  let first = if quoted { i + 1 } else { i }
  guard line.get(first) is Some(c) && alpha(c) else { return None }
  let end = @lexer.take_while(line, first + 1, c => name_unit(c, quoted))
  if quoted {
    if line.get(end) == Some('`') && name_end_char(line[end - 1]) {
      return suffix(end + 1)
    }
    return None
  }
  for j = end; j > first; j = j - 1 {
    if name_end_char(line[j - 1]) && suffix(j) is Some(n) {
      return Some(n)
    }
  }
  None
}

///|
fn find_unit(line : String, i : Int32, c : UInt16) -> Int32? {
  line.unsafe_view(start=i, end=line.length()).find_code_unit(c).map(n => i + n)
}

///|
fn delimited(
  line : String,
  i : Int32,
  c : UInt16,
  width : Int32,
  min_body : Int32,
) -> Int32? {
  for n in 0..<width {
    if line.get(i + n) != Some(c) {
      return None
    }
  }
  let body = i + width
  guard line.get(body) is Some(first) &&
    first != c &&
    !@tokenizer.is_space(first) else {
    return None
  }
  guard find_unit(line, body + 1, c) is Some(end) &&
    end - body >= min_body &&
    !@tokenizer.is_space(line[end - 1]) else {
    return None
  }
  for n in 1..<width {
    if line.get(end + n) != Some(c) {
      return None
    }
  }
  Some(end + width)
}

///|
fn digits(line : String, i : Int32) -> Int32 {
  @lexer.take_while(line, i, c => c is ('0'..<='9'))
}

///|
fn decimal(line : String, i : Int32) -> Int32? {
  let first = digits(line, i)
  guard first > i else { return None }
  for j = first; line.get(j) is Some('.' | ',') &&
     line.get(j + 1) is Some('0'..<='9'); {
    continue digits(line, j + 2)
  } nobreak {
    Some(j)
  }
}

///|
fn tail_after(line : String, i : Int32, text : String) -> Int32? {
  if literal(line, i, text) {
    Some(@tokenizer.whitespace_end(line, i + text.length()))
  } else {
    None
  }
}

///|
fn text_end(line : String, i : Int32) -> Int32? {
  let end = find_unit(line, i, '`').unwrap_or(line.length())
  if end > i {
    Some(end)
  } else {
    None
  }
}

///|
fn Pattern::end(rule : Pattern, cursor : Cursor, i : Int32) -> Int32? {
  let line = cursor.line
  let c = line.get(i)
  match rule {
    Strong => delimited(line, i, '*', 2, 1)
    Emphasis => delimited(line, i, '*', 1, 1)
    Literal => delimited(line, i, '`', 2, 2)
    SubstitutionRef | SubstitutionText => delimited(line, i, '|', 1, 1)
    Number => decimal(line, i)
    Positive | Negative => {
      let sign : UInt16 = if rule is Positive { '+' } else { '-' }
      if c is Some(n) && @tokenizer.is_space(n) && line.get(i + 1) == Some(sign) {
        decimal(line, i + 2)
      } else {
        None
      }
    }
    Uri => {
      guard c is Some('h' | 'H') else { return None }
      lexmatch line[i:] with longest {
        (
          re"^[Hh][Tt][Tt][Pp][Ss]?://[A-Za-z0-9_.\-]+\.[A-Za-z0-9_]{2,6}(?:/[A-Za-z0-9_#%&.,/:=?~\-]+)*" as uri,
          after=_,
        ) => Some(i + uri.length())
        _ => None
      }
    }
    NonWordOrEnd =>
      if c is Some(n) {
        if @lexer.ascii_word(n) {
          None
        } else {
          Some(i + 1)
        }
      } else {
        Some(i)
      }
    Examples => {
      let j = @tokenizer.whitespace_end(line, i)
      guard j > i else { return None }
      let end = if literal(line, j, ">>>") {
        j + 3
      } else if literal(line, j, "In [") {
        let n = digits(line, j + 4)
        guard n > j + 4 && literal(line, n, "]:") else { return None }
        n + 2
      } else {
        return None
      }
      if line.get(end) is Some(n) && @tokenizer.is_space(n) {
        Some(end + 1)
      } else {
        None
      }
    }
    Explicit =>
      if literal(line, i, "..") &&
        line.get(i + 2) is Some(n) &&
        @tokenizer.is_space(n) {
        Some(@tokenizer.whitespace_end(line, i + 3))
      } else {
        None
      }
    Section => {
      guard c is Some(n) &&
        n is ('!'..<='/' | ':'..<='@' | '['..<='`' | '{'..<='~') else {
        return None
      }
      let j = @lexer.take_while(line, i + 1, c => c == n)
      if j - i >= 4 && @tokenizer.whitespace_end(line, j) == line.length() {
        Some(line.length())
      } else {
        None
      }
    }
    Name => named(line, i, false, j => Some(j))
    DirectiveName | SubstitutionName => named(line, i, true, j => Some(j))
    LinkName =>
      if c == Some('_') {
        Some(i + 1)
      } else {
        named(line, i, true, j => Some(j))
      }
    RolePre | Role => {
      guard c == Some(':') && line.get(i + 1) is Some(initial) && alpha(initial) else {
        return None
      }
      let run = cursor.names.scan(line, i + 1)
      let j = run.colon
      guard j > i + 1 else { return None }
      if rule is Role {
        Some(@tokenizer.whitespace_end(line, j + 1))
      } else {
        guard j + 1 == run.end &&
          line.get(j + 1) == Some('`') &&
          text_end(line, j + 2) is Some(end) &&
          line.get(end) == Some('`') else {
          return None
        }
        Some(@tokenizer.whitespace_end(line, end + 1))
      }
    }
    RoleSuf | LinkRef2 => {
      guard c == Some('`') &&
        text_end(line, i + 1) is Some(end) &&
        line.get(end) == Some('`') else {
        return None
      }
      if rule is LinkRef2 {
        if line.get(end + 1) == Some('_') {
          Some(end + 2)
        } else {
          None
        }
      } else if line.get(end + 1) == Some(':') {
        named(line, end + 2, false, j => tail_after(line, j, ":"))
      } else {
        None
      }
    }
    Text2 => text_end(line, i)
    Substitution => {
      guard delimited(line, i, '|', 1, 1) is Some(j) else { return None }
      let k = @tokenizer.whitespace_end(line, j)
      if k > j {
        named(line, k, true, n => tail_after(line, n, "::"))
      } else {
        None
      }
    }
    Directive => named(line, i, true, j => tail_after(line, j, "::"))
    Link => {
      if literal(line, i, "__:") {
        return Some(@tokenizer.whitespace_end(line, i + 3))
      }
      if c == Some('_') {
        named(line, i + 1, true, j => tail_after(line, j, ":"))
      } else {
        None
      }
    }
    Footnote | FootnoteRef | Citation | CitationRef => {
      guard c == Some('[') else { return None }
      let tail = j => {
        if rule is (FootnoteRef | CitationRef) {
          if literal(line, j, "]_") {
            Some(j + 2)
          } else {
            None
          }
        } else {
          tail_after(line, j, "]")
        }
      }
      if rule is (Citation | CitationRef) {
        return named(line, i + 1, true, tail)
      }
      match line.get(i + 1) {
        Some('0'..<='9') => tail(digits(line, i + 1))
        Some('*') => tail(i + 2)
        Some('#') =>
          if line.get(i + 2) == Some(']') {
            tail(i + 2)
          } else {
            named(line, i + 2, true, tail)
          }
        _ => None
      }
    }
    Tail => Some(@tokenizer.whitespace_end(line, i))
    SubstitutionSepa =>
      if c is Some(n) && @tokenizer.is_space(n) {
        Some(@tokenizer.whitespace_end(line, i + 1))
      } else {
        None
      }
    DirectiveTail | SubstitutionTail => tail_after(line, i, "::")
    LinkTail => tail_after(line, i, ":")
    Colon => if c == Some(':') { Some(i + 1) } else { None }
    Tick => if c == Some('`') { Some(i + 1) } else { None }
    LinkHead => if c == Some('_') { Some(i + 1) } else { None }
    ColonTick =>
      if c == Some(':') && line.get(i + 1) == Some('`') {
        Some(i + 2)
      } else {
        None
      }
    TickColon =>
      if c == Some('`') && line.get(i + 1) == Some(':') {
        Some(i + 2)
      } else {
        None
      }
    TickUnderscore =>
      if c == Some('`') && line.get(i + 1) == Some('_') {
        Some(i + 2)
      } else {
        None
      }
    Underscores =>
      Some(
        if literal(line, i, "__") {
          i + 2
        } else if c == Some('_') {
          i + 1
        } else {
          i
        },
      )
    Verbatim | LatexLine | PythonLine => {
      let word = match rule {
        Verbatim => "::"
        LatexLine => "latex"
        _ => "python"
      }
      if tail_after(line, i, word) == Some(line.length()) {
        Some(line.length())
      } else {
        None
      }
    }
  }
}

///|
fn Cursor::match_reference(s : Cursor) -> Bool {
  let line = s.line
  let i = slice_index(line, s.pos)
  let end = if line.get(i) == Some('`') {
    named(line, i, true, j => {
      if line.get(j) == Some('_') {
        Some(if line.get(j + 1) == Some('_') { j + 2 } else { j + 1 })
      } else {
        None
      }
    })
  } else if line.get(i) is Some(first) && alpha(first) {
    let mark = s.names.scan(line, i).underscore
    if mark > i {
      Some(if line.get(mark + 1) == Some('_') { mark + 2 } else { mark + 1 })
    } else {
      None
    }
  } else {
    None
  }
  if end is Some(j) {
    s.pos += j - i
    true
  } else {
    false
  }
}

///|
fn Cursor::matches(s : Cursor, rule : Pattern, consume~ : Bool = true) -> Bool {
  let i = slice_index(s.line, s.pos)
  if rule.end(s, i) is Some(j) {
    if consume {
      s.pos += j - i
    }
    true
  } else {
    false
  }
}
