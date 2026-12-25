///|
let keywords_list : Array[String] = [
  "if", "else", "elseif", "while", "for", "begin", "let", "end", "do", "try", "catch",
  "finally", "return", "break", "continue", "global", "local", "const", "export",
  "import", "importall", "using", "function", "where", "macro", "module", "baremodule",
  "struct", "type", "mutable", "immutable", "quote", "typealias", "abstract", "primitive",
  "bitstype",
]

///|
let builtins_list : Array[String] = ["true", "false", "nothing", "NaN", "Inf"]

///|
let keywords : Set[String] = Set::from_array(keywords_list)

///|
let builtins : Set[String] = Set::from_array(builtins_list)

///|
priv enum Tok {
  Base
  Annotation
  Comment
  Char
  Str(String)
}

///|
struct State {
  indent_unit : Int32
  mut tokenize : Tok
  scopes : Array[String]
  mut last_token : String?
  mut leaving_expr : Bool
  mut is_definition : Bool
  mut nested_arrays : Int32
  mut nested_comments : Int32
  mut nested_generators : Int32
  mut nested_parameters : Int32
}

///|
fn State::base(self : State, stream : Cursor) -> String? {
  let line = stream.line
  let at = stream.offset()
  if stream.literal("#=", consume=false) {
    self.tokenize = Comment
    return self.run(stream)
  }
  let leaving = self.leaving_expr && stream.pos != stream.line_start
  self.leaving_expr = false
  if leaving && line.get(at) == Some('\'') {
    stream.consume(@lexer.take_while(line, at, c => c == '\''))
    return Some("operator")
  }
  if line.get(at) == Some('.') {
    let end = @lexer.take_while(line, at + 1, c => c == '.')
    stream.consume(end)
    return Some(if end - at >= 4 { "error" } else { "operator" })
  }
  let ch = line.get(stream.pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    stream.pos = @tokenizer.whitespace_end(line, stream.pos)
    return None
  }
  match ch {
    Some('#') => {
      stream.pos = line.length()
      return Some("comment")
    }
    Some('[') => {
      self.scopes.push("[")
      self.nested_arrays += 1
    }
    Some('(') => {
      self.scopes.push("(")
      self.nested_generators += 1
    }
    Some(']' | ')' as end) if (if end == ']' {
        self.nested_arrays > 0
      } else {
        self.nested_generators > 0
      }) => {
      let opener = if end == ']' {
        self.nested_arrays -= 1
        "["
      } else {
        self.nested_generators -= 1
        "("
      }
      while self.scopes.pop() is Some(s) && s != opener {
        continue
      }
      self.leaving_expr = true
    }
    _ => ()
  }
  if self.nested_arrays > 0 {
    if self.last_token == Some("end") && stream.literal(":") {
      return Some("operator")
    }
    if stream.literal("end") {
      return Some("number")
    }
  }
  let word = word(line, at)
  if word
    is ("begin"
    | "function"
    | "type"
    | "struct"
    | "immutable"
    | "let"
    | "macro"
    | "for"
    | "while"
    | "quote"
    | "if"
    | "else"
    | "elseif"
    | "try"
    | "finally"
    | "catch"
    | "do") {
    self.scopes.push(word)
  }
  if word is ("end" | "else" | "elseif" | "catch" | "finally") {
    ignore(self.scopes.pop())
  }
  if prefix(line, at, "::") && !(line.get(at + 2) is Some(':' | '$')) {
    stream.consume(at + 2)
    self.tokenize = Annotation
    return self.run(stream)
  }
  if !leaving && line.get(at) == Some(':') {
    match prefixed_end(line, at + 1) {
      Some(end) => {
        stream.consume(end)
        return Some("builtin")
      }
      None => ()
    }
  }
  if operator_end(line, at, prefixed=false) is Some(end) {
    stream.consume(end)
    return Some("operator")
  }
  if line.get(at) is Some(c) && digit(c) {
    stream.number()
    self.leaving_expr = true
    return Some("number")
  }
  if stream.literal("'") {
    self.tokenize = Char
    return self.run(stream)
  }
  let after = stream.scan_ahead(at, StringPrefix)
  if line.get(at) == Some('\u0060') || line.get(after) == Some('"') {
    let end = if line.get(at) == Some('\u0060') {
      at + 1
    } else if prefix(line, after, "\"\"\"") {
      after + 3
    } else {
      after + 1
    }
    stream.consume(end)
    let current = stream.current()
    let delimiter = if current.has_suffix("\"\"\"") {
      "\"\"\""
    } else if current.has_suffix("\"") {
      "\""
    } else {
      current
    }
    self.tokenize = Str(delimiter)
    return self.run(stream)
  }
  if line.get(at) == Some('@') {
    match prefixed_end(line, at + 1) {
      Some(end) => {
        stream.consume(end)
        return Some("meta")
      }
      None => ()
    }
  }
  if line.get(at) is Some(';' | ',' | '(' | ')' | '[' | ']' | '{' | '}') {
    stream.consume(at + 1)
    return None
  }
  if keywords.contains(word) {
    stream.consume(at + word.length())
    return Some("keyword")
  }
  if builtins.contains(word) {
    stream.consume(at + word.length())
    return Some("builtin")
  }
  if identifier_end(line, at, exclude_composition=true) is Some(end) {
    stream.consume(end)
    if self.is_definition ||
      self.last_token
      is Some("function" | "macro" | "type" | "struct" | "immutable") {
      self.is_definition = line.get(stream.pos) == Some('.')
      return Some(if self.is_definition { "variable" } else { "def" })
    }
    self.leaving_expr = true
    return Some("variable")
  }
  stream.next()
  Some("error")
}

///|
fn State::run(self : State, stream : Cursor) -> String? {
  let line = stream.line
  match self.tokenize {
    Base => self.base(stream)
    Annotation => {
      let at = stream.offset()
      stream.consume(
        @lexer.take_while(line, at, c => {
          !@tokenizer.is_space(c) &&
          !(c is (',' | ';' | '{' | '}' | '(' | ')' | '='))
        }),
      )
      if stream.literal("{") {
        self.nested_parameters += 1
      } else if stream.literal("}") && self.nested_parameters > 0 {
        self.nested_parameters -= 1
      }
      if self.nested_parameters > 0 {
        let end = stream.scan_ahead(stream.offset(), Parameter)
        if line.get(end) is Some('{' | '}') {
          stream.consume(end)
        } else {
          stream.next()
        }
      } else {
        self.tokenize = Base
      }
      Some("builtin")
    }
    Comment => {
      if stream.literal("#=") {
        self.nested_comments += 1
      }
      let mut i = stream.offset()
      while i < line.length() &&
            !line_break(line[i]) &&
            !prefix(line, i, "#=") &&
            !prefix(line, i, "=#") {
        i += 1
      }
      if prefix(line, i, "#=") || prefix(line, i, "=#") {
        stream.consume(i)
      } else {
        stream.pos = line.length()
      }
      if stream.literal("=#") {
        self.nested_comments -= 1
        if self.nested_comments == 0 {
          self.tokenize = Base
        }
      }
      Some("comment")
    }
    Char => {
      let at = stream.offset()
      let valid = if char_end(line, at) is Some(end) {
        stream.consume(end)
        true
      } else if unicode_escape(line, at) is Some((end, valid)) {
        stream.consume(end)
        if valid {
          stream.next()
        }
        valid
      } else {
        false
      }
      if valid {
        self.leaving_expr = true
        self.tokenize = Base
        return Some("string")
      }
      let from = stream.offset()
      let end = @lexer.take_while(line, from, c => c != '\'')
      if end > from && end < line.length() {
        stream.consume(end)
      } else {
        stream.pos = line.length()
      }
      if stream.literal("'") {
        self.tokenize = Base
      }
      Some("error")
    }
    Str(delimiter) => {
      if line.get(stream.pos) == Some('\\') {
        stream.pos += 1
        stream.next()
      } else if stream.literal(delimiter) {
        self.tokenize = Base
        self.leaving_expr = true
        return Some("string")
      } else if line.get(stream.pos) is Some('"' | '\u0060') {
        stream.pos += 1
      }
      if stream.pos >= 0 && stream.pos < line.length() {
        stream.pos = @lexer.take_while(line, stream.pos, c => {
          !(c is ('\\' | '"' | '\u0060'))
        })
      }
      Some("string")
    }
  }
}

///|
fn State::read(self : State, stream : Cursor) -> String? {
  let style = self.run(stream)
  if style is Some(_) {
    let current = stream.current()
    if !current.is_empty() {
      self.last_token = Some(current)
    }
  }
  style
}

///|
/// Start a Julia document and its indentation scopes.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    tokenize: Base,
    scopes: [],
    last_token: None,
    leaving_expr: false,
    is_definition: false,
    nested_arrays: 0,
    nested_comments: 0,
    nested_generators: 0,
    nested_parameters: 0,
  }
}

///|
/// Indentation for the next line, given its text after leading whitespace.
pub fn State::indentation(self : State, after : String) -> Int32 {
  let closes = after is ("]" | ")") ||
    named(after, 0, "end") ||
    named(after, 0, "catch") ||
    prefix(after, 0, "else") ||
    prefix(after, 0, "finally")
  (self.scopes.length() - (if closes { 1 } else { 0 })) * self.indent_unit
}

///|
/// Highlight a line, preserving Julia's lexical and indentation state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  // This cursor walks a single immutable line from left to right.
  let lookahead : Ref[Lookahead?] = { val: None, }
  @tokenizer.spans(line, pos => {
    let stream : Cursor = {
      line,
      pos,
      start: pos,
      lookahead: Some(lookahead),
      line_start: 0,
      width: @tokenizer.scalar_width,
    }
    let style = self.read(stream)
    (stream.pos, style)
  }).collect()
}

///|
/// Highlight a Julia document using line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, scopes: self.scopes.copy(), }
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  line_start : Int32,
) -> (Int32, String?) {
  let cursor : Cursor = {
    line,
    pos,
    start,
    line_start,
    lookahead: None,
    width: _ => 1,
  }
  let style = self.read(cursor)
  (cursor.pos, style)
}

///|
pub fn hint_words() -> Array[String] {
  keywords_list + builtins_list
}
