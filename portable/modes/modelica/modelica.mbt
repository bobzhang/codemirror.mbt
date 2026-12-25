// Modelica highlighting and structural indentation, from CodeMirror 5.

///|
priv enum Context {
  Normal
  BlockComment
  Quoted
}

///|
struct State {
  indent_unit : Int32
  styles : Map[String, String]
  mut context : Context
  mut level : Int32
  mut first_word : Bool
}

///|
let standard_styles : Map[String, String] = {
  let styles = Map([])
  for
    (list, style) in [
      (keywords_str, "keyword"),
      (builtin_str, "builtin"),
      (atoms_str, "atom"),
    ] {
    for w in list.split(" ") {
      styles[w.to_owned()] = style
    }
  }
  styles
}

///|
/// Start highlighting a Modelica document with the standard MIME vocabulary.
/// A custom word-to-style table may replace that vocabulary.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  word_styles~ : Map[String, String] = standard_styles,
) -> State {
  {
    indent_unit,
    styles: word_styles,
    context: Normal,
    level: 0,
    first_word: true,
  }
}

///|
fn State::block_comment(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  // An embedded stream's next() at a negative position returns the empty
  // string and advances once, which ends this particular scan in CodeMirror.
  if pos < 0 {
    return (pos + 1, Some("comment"))
  }
  for i in pos..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      self.context = Normal
      return (i + 2, Some("comment"))
    }
  }
  (pos.max(line.length()), Some("comment"))
}

///|
fn State::quoted(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == '"' && !escaped {
      self.context = Normal
      self.first_word = false
      return (i + 1, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  (pos.max(line.length()), Some("string"))
}

///|
fn number_end(line : String, pos : Int32) -> Int32 {
  let digit = fn(c : UInt16) { c is ('0'..<='9') }
  let mut end = @lexer.take_while(line, pos, digit)
  if line.get(end) == Some('.') {
    end = @lexer.take_while(line, end + 1, digit)
  }
  if line.get(end) is Some('e' | 'E') {
    end += 1
    if line.get(end) is Some('-' | '+') {
      end += 1
    }
    end = @lexer.take_while(line, end, digit)
  }
  end
}

///|
fn double_operator(first : UInt16, next : UInt16?) -> Bool {
  match (first, next) {
    (':' | '<' | '>' | '=', Some('='))
    | ('<', Some('>'))
    | ('.', Some('+' | '-' | '*' | '/' | '^')) => true
    _ => false
  }
}

///|
fn State::identifier_style(self : State, word : String) -> String? {
  if self.first_word {
    match word {
      "package" | "model" | "when" | "connector" => self.level += 1
      "end" if self.level > 0 => self.level -= 1
      _ => ()
    }
  }
  self.first_word = false
  Some(self.styles.get(word).unwrap_or("variable"))
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
  current : (Int32) -> String,
) -> (Int32, String?) {
  match self.context {
    BlockComment => return self.block_comment(line, pos)
    Quoted => return self.quoted(line, pos)
    Normal => ()
  }
  if sol {
    self.first_word = true
  }
  guard line.get(pos) is Some(c) else {
    if pos < 0 {
      return (pos + 1, Some("error"))
    }
    // CodeMirror's identifier-start regexp also matches JS undefined at EOL.
    return (pos, self.identifier_style(current(pos)))
  }
  if @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let next = line.get(pos + 1)
  match c {
    '/' if next == Some('/') => (line.length(), Some("comment"))
    '/' if next == Some('*') => {
      self.context = BlockComment
      self.block_comment(line, pos + 2)
    }
    _ if double_operator(c, next) => (pos + 2, Some("operator"))
    _ if ";=():,{}.*<>+-/^[]".contains_code_unit(c) =>
      (pos + 1, Some("operator"))
    '_' | 'a'..<='z' | 'A'..<='Z' => {
      let end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
      (end, self.identifier_style(current(end)))
    }
    '\'' if next is Some(after) && after != '\'' => {
      self.first_word = false
      let close = @lexer.take_while(line, pos + 1, c => c != '\'')
      if close < line.length() {
        (close + 1, Some("variable"))
      } else {
        (close, Some("error"))
      }
    }
    '"' => {
      self.context = Quoted
      self.quoted(line, pos + 1)
    }
    '0'..<='9' => {
      self.first_word = false
      (number_end(line, pos + 1), Some("number"))
    }
    _ => (pos + width(c), Some("error"))
  }
}

///|
/// Return the suggested indentation in columns. An open block comment or
/// string defers indentation to the editor.
pub fn State::indent(self : State, text_after : String) -> Int32? {
  guard self.context is Normal else { return None }
  let mut level = self.level
  for
    marker in [
      "algorithm", "equation", "initial algorithm", "initial equation", "end",
    ] {
    if text_after.contains(marker) {
      level -= 1
    }
  }
  Some(self.indent_unit * level.max(0))
}

///|
/// Tokenize a line, retaining indentation, quoted-string and block-comment state.
///
/// ```mbt check
/// test {
///   let s = @modelica.State::new()
///   assert_eq(s.tokenize_line("model M")[0].style, Some("keyword"))
///   assert_eq(s.indent("Real x;"), Some(2))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos == 0, @tokenizer.scalar_width, end => {
      line[pos:end].to_owned()
    })
  }).collect()
}

///|
/// Highlight a Modelica document with the standard language vocabulary.
/// Span endpoints are UTF-16 offsets at complete Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@modelica.tokenize("Real x;\r\n").length(), 2)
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
pub fn vocabulary() -> (String, String, String) {
  (keywords_str, builtin_str, atoms_str)
}
