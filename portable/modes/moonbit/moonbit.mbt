///|
#derive(Eq)
priv enum Phase {
  Code
  Quoted
  LineString
  Interpolation
  Brace
}

///|
struct State {
  mut phase : Phase
  stack : Array[Phase]
  indents : Array[Int32]
  indent_unit : Int32
  pending : Array[(Int32, String?)]
}

///|
/// A fresh MoonBit lexer, including nested string interpolation and indentation.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { phase: Code, stack: [], indents: [], indent_unit, pending: [], }
}

///|
fn State::push(self : State, next : Phase) -> Unit {
  self.stack.push(self.phase)
  self.phase = next
}

///|
fn ident(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn word_style(word : String) -> String? {
  match word {
    "as"
    | "async"
    | "break"
    | "catch"
    | "const"
    | "continue"
    | "declare"
    | "defer"
    | "derive"
    | "else"
    | "enum"
    | "enumview"
    | "extern"
    | "fn"
    | "fnalias"
    | "for"
    | "guard"
    | "if"
    | "impl"
    | "in"
    | "is"
    | "let"
    | "letrec"
    | "lexmatch"
    | "loop"
    | "match"
    | "mut"
    | "noraise"
    | "nobreak"
    | "priv"
    | "pub"
    | "raise"
    | "readonly"
    | "return"
    | "struct"
    | "suberror"
    | "test"
    | "trait"
    | "traitalias"
    | "try"
    | "type"
    | "typealias"
    | "using"
    | "where"
    | "while"
    | "with" => Some("keyword")
    "Int"
    | "Int8"
    | "Int16"
    | "Int64"
    | "UInt"
    | "UInt8"
    | "UInt16"
    | "UInt64"
    | "Byte"
    | "Bool"
    | "Char"
    | "Double"
    | "Float"
    | "String"
    | "StringView"
    | "Bytes"
    | "BytesView"
    | "Unit"
    | "Array"
    | "ArrayView"
    | "FixedArray"
    | "ReadOnlyArray"
    | "Map"
    | "Set"
    | "Option"
    | "Result"
    | "Ref"
    | "Iter"
    | "Iter2"
    | "Json"
    | "BigInt"
    | "Error"
    | "Self" => Some("atom")
    "true" | "false" | "Some" | "None" | "Ok" | "Err" | "self" =>
      Some("builtin")
    _ => None
  }
}

///|
fn hex(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'A'..<='F' | 'a'..<='f')
}

///|
fn char_end(line : String, quote : Int32) -> Int32? {
  let first = quote + 1
  guard line.get(first) is Some(c) else { return None }
  let slash = ('\\' : UInt16)
  let end = if c != slash {
    if c == '\'' {
      return None
    }
    first + 1
  } else {
    let from = first + 2
    match line.get(first + 1) {
      Some('n' | 't' | 'r' | 'b' | '\'' | '"' | '\\' | '0') => from
      Some('u') if line.get(from) == Some('{') => {
        let close = @lexer.take_while(line, from + 1, hex)
        guard close > from + 1 && line.get(close) == Some('}') else {
          return None
        }
        close + 1
      }
      Some('o' | 'x' | 'u' as kind) => {
        let size = match kind {
          'o' => 3
          'x' => 2
          _ => 4
        }
        for i in from..<(from + size) {
          guard line.get(i) is Some(n) &&
            (if kind == 'o' { n is ('0'..<='7') } else { hex(n) }) else {
            return None
          }
        }
        from + size
      }
      _ => return None
    }
  }
  if line.get(end) == Some('\'') {
    Some(end + 1)
  } else {
    None
  }
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9') || c == '_'
}

///|
fn number_end(line : String, pos : Int32) -> Int32 {
  let base = if line[pos] == '0' {
    match line.get(pos + 1) {
      Some('x' | 'X') => Some(c => hex(c) || c == '_')
      Some('o' | 'O') => Some(c => c is ('0'..<='7' | '_'))
      Some('b' | 'B') => Some(c => c is ('0' | '1' | '_'))
      _ => None
    }
  } else {
    None
  }
  let radix_end = base
    .map(f => @lexer.take_while(line, pos + 2, f))
    .unwrap_or(0)
  let end = if radix_end > pos + 2 {
    radix_end
  } else {
    let digits = @lexer.take_while(line, pos + 1, digit)
    let fraction = if line.get(digits) == Some('.') &&
      line.get(digits + 1) != Some('.') {
      @lexer.take_while(line, digits + 1, digit)
    } else {
      digits
    }
    if line.get(fraction) is Some('E' | 'e') {
      let first = if line.get(fraction + 1) is Some('+' | '-') {
        fraction + 2
      } else {
        fraction + 1
      }
      let e = @lexer.take_while(line, first, digit)
      if e > first {
        e
      } else {
        fraction
      }
    } else {
      fraction
    }
  }
  match line.get(end) {
    Some('U') if line.get(end + 1) == Some('L') => end + 2
    Some('U' | 'L' | 'N' | 'F') => end + 1
    _ => end
  }
}

///|
fn generic_tail(line : String, open : Int32) -> (Int32, Int32)? {
  let rest = line.unsafe_view(start=open + 1, end=line.length())
  guard rest.find_code_unit(']') is Some(index) else { return None }
  let end = open + index + 2
  Some((end, @tokenizer.whitespace_end(line, end)))
}

///|
fn State::definition(
  self : State,
  line : String,
  end : Int32,
  word : String,
  generic : (Int32) -> (Int32, Int32)?,
) -> Bool {
  let function = word == "fn"
  let binding = word == "let"
  let type_def = word
    is ("struct"
    | "enum"
    | "trait"
    | "type"
    | "suberror"
    | "typealias"
    | "traitalias")
  guard function || binding || type_def else { return false }
  let (generic_end, first) = if function && line.get(end) == Some('[') {
    guard generic(end) is Some(tail) else { return false }
    tail
  } else {
    (end, @tokenizer.whitespace_end(line, end))
  }
  guard first > generic_end &&
    line.get(first) is Some(initial) &&
    ident(initial) else {
    return false
  }
  if type_def && !(initial is ('A'..<='Z')) {
    return false
  }
  let name_end = @lexer.take_while(line, first + 1, @lexer.ascii_word)
  let prefix_end = if function &&
    initial is ('A'..<='Z') &&
    line.get(name_end) == Some(':') &&
    line.get(name_end + 1) == Some(':') &&
    line.get(name_end + 2) is Some(c) &&
    ident(c) {
    name_end + 2
  } else if binding && line.unsafe_view(start=first, end=name_end) == "mut" {
    let name = @tokenizer.whitespace_end(line, name_end)
    if name > name_end && line.get(name) is Some(c) && ident(c) {
      name
    } else {
      first
    }
  } else {
    first
  }
  if generic_end > end {
    self.pending.push((generic_end - end, None))
  }
  self.pending.push((first - generic_end, None))
  if prefix_end > first {
    self.pending.push(
      (
        prefix_end - first,
        Some(if function { "variable-3" } else { "keyword" }),
      ),
    )
  }
  let name_limit = if prefix_end == first {
    name_end
  } else {
    @lexer.take_while(line, prefix_end + 1, @lexer.ascii_word)
  }
  self.pending.push((name_limit - prefix_end, Some("def")))
  true
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('-' | '+' | '*' | '/' | '%' | '=' | '<' | '>' | '!' | '&' | '|' | '^')
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
}

///|
fn State::code(
  self : State,
  line : String,
  pos : Int32,
  indent : () -> Int32,
  generic : (Int32) -> (Int32, Int32)?,
) -> (Int32, String?) {
  let c = line[pos]
  let next = line.get(pos + 1)
  if self.phase is (Interpolation | Brace) {
    if c == '{' {
      self.push(Brace)
      return (pos + 1, None)
    }
    if c == '}' {
      let style = if self.phase == Interpolation {
        Some("string-2")
      } else {
        None
      }
      self.phase = self.stack.pop().unwrap()
      return (pos + 1, style)
    }
  }
  if (c == '/' && next == Some('/')) || (c == '#' && next == Some('|')) {
    return (
      @lexer.take_while(line, pos + 2, dot),
      Some(if c == '/' { "comment" } else { "string" }),
    )
  }
  if c == '$' && next == Some('|') {
    self.push(LineString)
    return (pos + 2, Some("string"))
  }
  if c == '"' || (c == 'b' && next == Some('"')) {
    self.push(Quoted)
    return (pos + (if c == 'b' { 2 } else { 1 }), Some("string"))
  }
  if c == '\'' || (c == 'b' && next == Some('\'')) {
    if char_end(line, pos + (if c == 'b' { 1 } else { 0 })) is Some(end) {
      return (end, Some("string-2"))
    }
  }
  if (c == '#' || c == '@') && next is Some(n) && ident(n) {
    let extra : UInt16 = if c == '#' { '.' } else { '/' }
    return (
      @lexer.take_while(line, pos + 2, k => @lexer.ascii_word(k) || k == extra),
      Some("meta"),
    )
  }
  if c is ('0'..<='9') {
    return (number_end(line, pos), Some("number"))
  }
  if ident(c) {
    let end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
    let word = line.unsafe_view(start=pos, end~).to_owned()
    if self.definition(line, end, word, generic) {
      return (end, Some("keyword"))
    }
    if word_style(word) is Some(style) {
      return (end, Some(style))
    }
    if line.get(end) is Some('~' | '?') &&
      !(line.get(end + 1) is Some('=' | '?')) {
      return (end + 1, Some("attribute"))
    }
    return (
      end,
      Some(if c is ('A'..<='Z') { "variable-3" } else { "variable" }),
    )
  }
  if c == '.' && next == Some('.') {
    return (
      if line.get(pos + 2) is Some('<' | '=') {
        pos + 3
      } else {
        pos + 2
      },
      Some("operator"),
    )
  }
  if c is ('-' | '=' | '|') && next == Some('>') {
    return (pos + 2, Some("operator"))
  }
  if operator(c) {
    return (@lexer.take_while(line, pos + 1, operator), Some("operator"))
  }
  if self.phase == Code {
    if c is ('{' | '[' | '(') {
      self.indents.push(indent() + self.indent_unit)
    } else if c is ('}' | ']' | ')') {
      ignore(self.indents.pop())
    }
  }
  (pos + 1, None)
}

///|
fn State::read(
  self : State,
  line : String,
  offset : Int32,
  sol : Bool,
  indent : () -> Int32,
  generic : (Int32) -> (Int32, Int32)?,
) -> (Int32, String?) {
  if !self.pending.is_empty() {
    let (n, style) = self.pending.remove(0)
    return (offset + n, style)
  }
  if self.phase is (Quoted | LineString) && sol {
    self.phase = self.stack.pop().unwrap()
    return (offset, None)
  }
  let pos = if offset < 0 {
    (line.length() + offset).max(0)
  } else {
    offset.min(line.length())
  }
  guard pos < line.length() else {
    return (if offset < line.length() { offset + 1 } else { offset }, None)
  }
  let (end, style) = match self.phase {
    Code | Interpolation | Brace => self.code(line, pos, indent, generic)
    Quoted | LineString => {
      let c = line[pos]
      if c == '\\' && line.get(pos + 1) == Some('{') {
        self.push(Interpolation)
        (pos + 2, Some("string-2"))
      } else if self.phase == LineString {
        let n = line.unsafe_view(start=pos, end=line.length()).find("\\{")
        (n.map(i => pos + i).unwrap_or(line.length()), Some("string"))
      } else if c == '"' {
        self.phase = self.stack.pop().unwrap()
        (pos + 1, Some("string"))
      } else if c == '\\' {
        (
          if line.get(pos + 1) is Some(next) && dot(next) {
            pos + 2
          } else {
            pos + 1
          },
          Some("string-2"),
        )
      } else {
        (
          @lexer.take_while(line, pos, c => c != '"' && c != '\\'),
          Some("string"),
        )
      }
    }
  }
  (offset + (end - pos), style)
}

///|
pub fn State::indent(self : State, after : String) -> Int32? {
  if self.phase is (Quoted | LineString) {
    return None
  }
  let mut depth = self.indents.length()
  if self.phase == Code {
    for i = 0; i < after.length() && depth > 0; i = i + 1 {
      if !(after[i] is (')' | ']' | '}')) {
        break
      }
      depth -= 1
    }
  }
  Some(self.indents.get(depth - 1).unwrap_or(0))
}

///|
/// Read a physical line with complete scalar boundaries and UTF-16 offsets.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let mut checked_until = 0
  let mut tail : (Int32, Int32)? = None
  let generic = open => {
    // Token offsets advance monotonically in an immutable physical line.
    // Every opener before this closing bracket shares the same suffix.
    if open >= checked_until {
      tail = generic_tail(line, open)
      checked_until = tail.map(pair => pair.0).unwrap_or(line.length())
    }
    tail
  }
  @lexer.spans_from_code_units(line, pos => {
    let first = self.read(
      line,
      pos,
      pos == 0,
      () => source.indentation(),
      generic,
    )
    if first.0 == pos {
      self.read(line, pos, pos == 0, () => source.indentation(), generic)
    } else {
      first
    }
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
fn Phase::name(self : Phase) -> String {
  match self {
    Code => "start"
    Quoted => "string"
    LineString => "line_string"
    Interpolation => "interp"
    Brace => "brace"
  }
}

///|
pub fn State::copy(self : State) -> State {
  {
    ..self,
    stack: self.stack.copy(),
    indents: self.indents.copy(),
    pending: self.pending.copy(),
  }
}

///|
pub fn State::phase_name(self : State) -> String {
  self.phase.name()
}

///|
pub fn State::phase_stack(self : State) -> Iter[String] {
  self.stack.iter().map(p => p.name())
}

///|
pub fn State::indent_levels(self : State) -> Iter[Int32] {
  self.indents.iter()
}

///|
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  indent : () -> Int32,
) -> (Int32, String?) {
  self.read(line, pos, sol, indent, open => generic_tail(line, open))
}
