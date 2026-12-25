///|
priv enum Literal {
  Normal
  Quoted(UInt16)
  Comment
}

///|
/// The outer PEG grammar when the host supplies the JavaScript action reader.
struct Grammar {
  mut literal : Literal
  mut character_class : Bool
  mut braced : Int32
}

///|
/// Start a grammar without allocating an embedded JavaScript state.
#alias(new, pending_deprecated="Use `Grammar(...)` instead")
pub fn Grammar::Grammar() -> Grammar {
  { literal: Normal, character_class: false, braced: 0, }
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn pair(line : String, at : Int32, a : UInt16, b : UInt16) -> Bool {
  line.get(at) == Some(a) && line.get(at + 1) == Some(b)
}

///|
fn js_dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | '\u2028' | '\u2029'))
}

///|
fn Grammar::quoted(
  self : Grammar,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let mut i = pos
  // Regexp matching uses slice(pos), whereas peek reads the raw code unit.
  while i < 0 {
    let at = offset(line, i)
    let end = if at < line.length() {
      @lexer.take_while(line, at + 1, c => !(c is ('\\' | '\'' | '"')))
    } else {
      at
    }
    i += (end - at).max(1)
  }
  while i < line.length() {
    let c = line[i]
    i += 1
    if c == quote {
      self.literal = Normal
      break
    }
    if c == '\\' && i < line.length() {
      i += 1
    }
  }
  (i, Some("property string"))
}

///|
fn Grammar::comment(
  self : Grammar,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let mut i = pos
  while i < 0 {
    let at = offset(line, i)
    if pair(line, at, '*', '/') {
      self.literal = Normal
      return (i + 2, Some("comment"))
    }
    let end = if at < line.length() {
      @lexer.take_while(line, at + 1, c => c != '*')
    } else {
      at
    }
    i += (end - at).max(1)
  }
  if i < line.length() &&
    line.unsafe_view(start=i, end=line.length()).find("*/") is Some(delta) {
    self.literal = Normal
    return (i + delta + 2, Some("comment"))
  }
  (line.length().max(i), Some("comment"))
}

///|
fn Grammar::class_end(self : Grammar, line : String, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() {
    let at = offset(line, i)
    let end = @lexer.take_while(line, at, c => !(c is (']' | '\\')))
    if end > at {
      i += end - at
    } else if line.get(at) == Some('\\') &&
      line.get(at + 1) is Some(c) &&
      js_dot(c) {
      i += 2
    } else {
      self.character_class = false
      break
    }
  }
  i
}

///|
/// Read the next grammar token. JavaScript supplies the style and raw token text
/// from its own callback so nested action braces count the same as in the host.
pub fn Grammar::read(
  self : Grammar,
  line : String,
  pos : Int32,
  read_js : (Int32) -> (Int32, String?, StringView),
) -> (Int32, String?) {
  let at = offset(line, pos)
  let ch = line.get(pos)
  match self.literal {
    Quoted(q) => return self.quoted(line, pos, q)
    Comment => return self.comment(line, pos)
    Normal => ()
  }
  if ch is Some('"' | '\'' as q) {
    self.literal = Quoted(q)
    return self.quoted(line, pos + 1, q)
  }
  if pair(line, at, '/', '*') {
    self.literal = Comment
    return self.comment(line, pos + 2)
  }
  if self.character_class {
    return (self.class_end(line, pos), None)
  }
  if ch == Some('[') {
    self.character_class = true
    return (pos + 1, Some("bracket"))
  }
  if pair(line, at, '/', '/') {
    return (line.length(), Some("comment"))
  }
  if self.braced != 0 || ch == Some('{') {
    let (end, style, current) = read_js(pos)
    if style is (None | Some("")) {
      for i in 0..<current.length() {
        match current[i] {
          '{' => self.braced += 1
          '}' => self.braced -= 1
          _ => ()
        }
      }
    }
    return (end, style)
  }
  if line.get(at) is Some('a'..<='z' | 'A'..<='Z' | '_') {
    let end = pos + (@lexer.take_while(line, at + 1, @lexer.ascii_word) - at)
    return (
      end,
      if line.get(end) == Some(':') {
        Some("variable")
      } else {
        Some("variable-2")
      },
    )
  }
  if ch is Some(']' | '(' | ')') {
    return (pos + 1, Some("bracket"))
  }
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  (if pos < line.length() { pos + 1 } else { pos }, None)
}

///|
struct State {
  grammar : Grammar
  js : @javascript.State
}

///|
/// Start a PEG.js grammar and its embedded JavaScript action parser.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { grammar: Grammar::new(), js: @javascript.State::new(), }
}

///|
/// Highlight a grammar line; JavaScript actions share the JavaScript package's parser.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let reader = self.js.line_reader(@tokenizer.Line::new(line, tab_size~))
  let js = pos => {
    let (end, style) = reader(pos)
    (end, style, line.unsafe_view(start=pos, end~))
  }
  @lexer.spans_from_code_units(line, pos => {
    let (end, style) = self.grammar.read(line, pos, js)
    if end == pos {
      self.grammar.read(line, pos, js)
    } else {
      (end, style)
    }
  })
}

///|
/// Highlight a PEG.js document with line-relative UTF-16 offsets.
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
/// Copy the outer grammar independently of the host's JavaScript state.
pub fn Grammar::copy(self : Grammar) -> Grammar {
  { ..self, }
}
