///|
fn words(s : String) -> Map[String, Unit] {
  let m = Map([])
  for w in s.split(" ") {
    m[w.to_owned()] = ()
  }
  m
}

///|
let keywords : Map[String, Unit] = words(
  "abstract as assert boolean break byte case catch char class const continue def default " +
  "do double else enum extends final finally float for goto if implements import in " +
  "instanceof int interface long native new package private protected public return " +
  "short static strictfp super switch synchronized threadsafe throw throws trait transient " +
  "try void volatile while",
)

///|
let block_keywords : Map[String, Unit] = words(
  "catch class def do else enum finally for if interface switch trait try while",
)

///|
let standalone_keywords : Map[String, Unit] = words("return break continue")

///|
let atoms : Map[String, Unit] = words("null true false this")

///|
priv enum Tok {
  Base
  Str(UInt16, Bool)
  /// The brace depth is shared between copies, like the original's closure
  /// variable.
  BaseUntilBrace(Ref[Int32])
  VariableDeref
  Comment
}

///|
fn expect_expression(last : String?, newline : Bool) -> Bool {
  match last {
    None => true
    Some(l) =>
      l == "" ||
      l == "operator" ||
      l == "->" ||
      (l.length() == 1 && ".[{(,;:".contains_code_unit(l[0])) ||
      l == "newstatement" ||
      l == "keyword" ||
      l == "proplabel" ||
      (l == "standalone" && !newline)
  }
}

///|
struct State {
  stack : Array[Tok]
  mut last_token : String?
  mut punctuation : String?
}

///|
/// Start a Groovy document in its base grammar.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { stack: [Base], last_token: None, punctuation: None, }
}

///|
fn State::top(self : State) -> Tok {
  self.stack[self.stack.length() - 1]
}

///|
priv struct Cursor {
  line : String
  start : Int32
  mut pos : Int32
}

///|
fn Cursor::next(s : Cursor) -> UInt16? {
  let c = s.line.get(s.pos)
  if s.pos < s.line.length() {
    s.pos += 1
  }
  c
}

///|
fn Cursor::eat(s : Cursor, c : UInt16) -> Bool {
  if s.line.get(s.pos) == Some(c) {
    s.pos += 1
    true
  } else {
    false
  }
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
fn Cursor::double_quote(s : Cursor, q : UInt16) -> Bool {
  let i = index_at(s.line, s.pos)
  if index_at(s.line, s.pos + 2) - i == 2 &&
    s.line[i] == q &&
    s.line[i + 1] == q {
    s.pos += 2
    true
  } else {
    false
  }
}

///|
fn Cursor::run_units(s : Cursor, f : (UInt16) -> Bool) -> Unit {
  if s.pos >= 0 && s.pos < s.line.length() {
    s.pos = @lexer.take_while(s.line, s.pos, f)
  }
}

///|
fn Cursor::word(s : Cursor) -> String {
  let a = index_at(s.line, s.start)
  let b = index_at(s.line, s.pos)
  if b <= a ||
    b - a > "synchronized".length() ||
    s.line[a].is_trailing_surrogate() ||
    s.line[b - 1].is_leading_surrogate() {
    ""
  } else {
    s.line[a:b].to_owned()
  }
}

///|
fn word_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '$'
}

///|
fn State::string(
  self : State,
  s : Cursor,
  q : UInt16,
  triple : Bool,
) -> String? {
  let mut escaped = false
  let mut end = !triple
  while s.pos < s.line.length() {
    let c = s.next()
    if c == Some(q) && !escaped && (!triple || s.double_quote(q)) {
      end = true
      break
    }
    if q == '"' && c == Some('$') && !escaped {
      if s.eat('{') {
        self.stack.push(BaseUntilBrace(Ref(1)))
        return Some("string")
      }
      if s.line.get(index_at(s.line, s.pos)) is Some(k) && @lexer.ascii_word(k) {
        self.stack.push(VariableDeref)
        return Some("string")
      }
    }
    escaped = !escaped && c == Some('\\')
  }
  if end {
    ignore(self.stack.pop())
  }
  Some("string")
}

///|
fn State::start_string(self : State, s : Cursor, q : UInt16) -> String? {
  let triple = if q != '/' && s.eat(q) {
    if !s.eat(q) {
      return Some("string")
    }
    true
  } else {
    false
  }
  self.stack.push(Str(q, triple))
  self.string(s, q, triple)
}

///|
fn State::comment(self : State, s : Cursor) -> String? {
  let mut star = false
  while s.pos < s.line.length() {
    let c = s.next()
    if star && c == Some('/') {
      ignore(self.stack.pop())
      break
    }
    star = c == Some('*')
  }
  Some("comment")
}

///|
fn State::base(self : State, s : Cursor) -> String? {
  let ch = s.next()
  match ch {
    Some('"' | '\'' as q) => return self.start_string(s, q)
    Some(c) if "[]{}(),;:.".contains_code_unit(c) => {
      self.punctuation = Some(c.to_char().unwrap().to_string())
      return None
    }
    Some('0'..<='9') => {
      // The original /eE/ and /\\+\\-/ never match a single code unit.
      s.run_units(c => @lexer.ascii_word(c) || c == '.')
      return Some("number")
    }
    Some('/') if s.eat('*') => {
      self.stack.push(Comment)
      return self.comment(s)
    }
    Some('/') if s.eat('/') => {
      s.pos = s.line.length()
      return Some("comment")
    }
    Some('/') if expect_expression(self.last_token, false) =>
      return self.start_string(s, '/')
    Some('-') if s.eat('>') => {
      self.punctuation = Some("->")
      return None
    }
    Some(c) if "+-*&%=<>!?|/~".contains_code_unit(c) => {
      s.run_units(u => "+-*&%=<>|~".contains_code_unit(u))
      return Some("operator")
    }
    _ => ()
  }
  s.run_units(word_unit)
  if ch == Some('@') {
    s.run_units(c => word_unit(c) || c == '.')
    return Some("meta")
  }
  if self.last_token == Some(".") {
    return Some("property")
  }
  if s.eat(':') {
    self.punctuation = Some("proplabel")
    return Some("property")
  }
  let word = s.word()
  if atoms.contains(word) {
    return Some("atom")
  }
  if keywords.contains(word) {
    if block_keywords.contains(word) {
      self.punctuation = Some("newstatement")
    } else if standalone_keywords.contains(word) {
      self.punctuation = Some("standalone")
    }
    return Some("keyword")
  }
  Some("variable")
}

///|
fn State::run(self : State, s : Cursor) -> String? {
  match self.top() {
    Base => self.base(s)
    Comment => self.comment(s)
    Str(q, t) => self.string(s, q, t)
    BaseUntilBrace(depth) => {
      if s.line.get(s.pos) == Some('}') {
        depth.val -= 1
        if depth.val == 0 {
          ignore(self.stack.pop())
          return self.run(s)
        }
      } else if s.line.get(s.pos) == Some('{') {
        depth.val += 1
      }
      self.base(s)
    }
    VariableDeref => {
      let i = index_at(s.line, s.pos)
      let dot = s.line.get(i) == Some('.')
      let end = if dot {
        i + 1
      } else {
        @lexer.take_while(s.line, i, word_unit)
      }
      if end == i {
        ignore(self.stack.pop())
        return self.run(s)
      }
      s.pos += end - i
      // The original consumes the next separator or first name unit here.
      let j = index_at(s.line, s.pos)
      if s.line.get(j) is Some(c) && (if dot { word_unit(c) } else { c == '.' }) {
        s.pos += 1
      } else {
        ignore(self.stack.pop())
      }
      if dot {
        None
      } else {
        Some("variable")
      }
    }
  }
}

///|
fn State::read(self : State, s : Cursor) -> String? {
  if s.line.get(s.pos) is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
    return None
  }
  self.punctuation = None
  let style = self.run(s)
  if style != Some("comment") {
    self.last_token = match self.punctuation {
      Some(p) => Some(p)
      None => style
    }
  }
  style
}

///|
/// Read one Groovy source line, preserving strings, nested interpolation and
/// expression context. Spans have scalar-aligned UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @groovy.State::new().tokenize_line("def name")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    let cursor : Cursor = { line, start: pos, pos, }
    let style = self.read(cursor)
    (cursor.pos, style)
  })
}

///|
/// Highlight all lines, including empty lines and trailing line breaks.
///
/// ```mbt check
/// test {
///   assert_eq(@groovy.tokenize("x\r\n")[1], [])
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the editor tokenizer stack, sharing the brace depth of active string interpolations.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, stack: self.stack.copy(), }
}

///|
pub fn State::expects_expression(self : State) -> Bool {
  expect_expression(self.last_token, true)
}

///|
pub fn State::at_base(self : State) -> Bool {
  self.top() is (Base | BaseUntilBrace(_))
}

///|
/// Read the editor lexical step at raw UTF-16 positions. The editor consumes
/// whitespace before calling this method and uses the returned punctuation for indentation.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?, String?) {
  let cursor : Cursor = { line, pos, start, }
  let style = self.read(cursor)
  (cursor.pos, style, self.punctuation)
}
