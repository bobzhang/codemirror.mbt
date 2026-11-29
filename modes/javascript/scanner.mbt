///|
fn ret(st : State, tp : String, style? : String, cont? : String) -> String? {
  st.conf.ty = tp
  st.conf.content = cont.unwrap_or("")
  style
}

///|
fn operator_char(c : UInt16?) -> Bool {
  c
  is Some(
    '+'
    | '-'
    | '*'
    | '&'
    | '%'
    | '='
    | '<'
    | '>'
    | '!'
    | '?'
    | '|'
    | '~'
    | '^'
    | '@',
  )
}

///|
fn allows_expression(ty : String) -> Bool {
  ty
  is ("operator"
  | "sof"
  | "keyword b"
  | "keyword c"
  | "keyword d"
  | "case"
  | "new"
  | "export"
  | "default"
  | "spread"
  | "["
  | "{"
  | "}"
  | "("
  | ","
  | ";"
  | ":"
  | "=>")
}

///|
fn follows_quasi_brace(line : String, pos : Int32) -> Bool {
  let mut end = slice_index(line, pos)
  while end > 0 && @tokenizer.is_space(line[end - 1]) {
    end -= 1
  }
  end > 0 && line[end - 1] == '{'
}

///|
/// Whether an embedded expression can start at a UTF-16 offset in this line.
pub fn State::expression_allowed(
  self : State,
  line : String,
  pos : Int32,
) -> Bool {
  (self.tokenize == Base && allows_expression(self.last_type)) ||
  (self.last_type == "quasi" && follows_quasi_brace(line, pos))
}

///|
fn is_continued_statement(st : State, text : String) -> Bool {
  st.last_type is ("operator" | ",") ||
  operator_char(text.get(0)) ||
  text.get(0) is Some(',' | '.')
}

///|
fn digit_or_separator(c : UInt16) -> Bool {
  c is ('0'..<='9' | '_')
}

///|
fn exponent_end(line : String, pos : Int32) -> Int32 {
  if !(line.get(pos) is Some('e' | 'E')) {
    return pos
  }
  let from = if line.get(pos + 1) is Some('+' | '-') {
    pos + 2
  } else {
    pos + 1
  }
  let end = @lexer.take_while(line, from, digit_or_separator)
  if end > from {
    end
  } else {
    pos
  }
}

///|
fn radix_end(line : String, pos : Int32) -> Int32? {
  let end = match line.get(pos) {
    Some('x') =>
      @lexer.take_while(line, pos + 1, c => {
        digit_or_separator(c) || c is ('a'..<='f' | 'A'..<='F')
      })
    Some('o') =>
      @lexer.take_while(line, pos + 1, c => c == '_' || c is ('0'..<='7'))
    Some('b') => @lexer.take_while(line, pos + 1, c => c is ('_' | '0' | '1'))
    _ => return None
  }
  if end == pos + 1 {
    None
  } else {
    Some(if line.get(end) == Some('n') { end + 1 } else { end })
  }
}

///|
fn decimal_end(line : String, pos : Int32) -> Int32 {
  let end = @lexer.take_while(line, pos, digit_or_separator)
  match line.get(end) {
    Some('n') => end + 1
    Some('.') =>
      exponent_end(line, @lexer.take_while(line, end + 1, digit_or_separator))
    _ => exponent_end(line, end)
  }
}

///|
fn regexp_flags(line : String, pos : Int32) -> Int32 {
  let mut mask = 0
  let mut i = pos
  while i < line.length() {
    let bit = match line[i] {
      'g' => 1
      'i' => 2
      'm' => 4
      'y' => 8
      'u' => 16
      's' => 32
      _ => break
    }
    if (mask & bit) != 0 {
      return pos
    }
    mask = mask | bit
    i += 1
  }
  if line.get(i) is Some(c) && @lexer.ascii_word(c) {
    pos
  } else {
    i
  }
}

///|
fn read_regexp(stream : Cursor) -> Unit {
  let mut escaped = false
  while stream.pos < stream.string.length() {
    let next = stream.next()
    if !escaped {
      if next == Some('/') {
        break
      }
      if next == Some('[') {
        let (close, _) = (stream.closing_delimiter)("]", stream.pos)
        guard close is Some(i) else {
          stream.pos = stream.string.length()
          break
        }
        stream.pos = i + 1
      }
    }
    escaped = !escaped && next == Some('\\')
  }
  stream.pos = regexp_flags(stream.string, stream.pos)
}

///|
fn async_follows(stream : Cursor, pos : Int32) -> Bool {
  let line = stream.string
  let mut i = @tokenizer.whitespace_end(line, pos)
  while starts_at(line, i, "/*") {
    match (stream.find_literal)("*/", i + 2) {
      Some(end) => i = @tokenizer.whitespace_end(line, end + 2)
      None => return false
    }
  }
  line.get(i) is Some(c) && (c is ('[' | '(') || @lexer.ascii_word(c))
}

///|
let jsonld_words : Set[String] = Set::from_array([
  "context", "id", "value", "language", "type", "container", "list", "set", "reverse",
  "index", "base", "vocab", "graph",
])

///|
fn token_string(quote : UInt16, stream : Cursor, st : State) -> String? {
  let line = stream.string
  if st.conf.jsonld_mode && line.get(stream.pos) == Some('@') {
    let from = stream.pos + 1
    let end = @lexer.take_while(line, from, c => c is ('a'..<='z'))
    if line.get(end) == Some('"') &&
      jsonld_words.contains(line[from:end].to_owned()) {
      stream.pos = end + 1
      st.tokenize = Base
      return ret(st, "jsonld-keyword", style="meta")
    }
  }
  let delimiter = if quote == '\'' { "'" } else { "\"" }
  let (hit, escaped) = (stream.closing_delimiter)(
    delimiter,
    stream.pos.max(0).min(line.length()),
  )
  stream.pos = hit.map(i => i + 1).unwrap_or(line.length()).max(stream.pos)
  if !escaped {
    st.tokenize = Base
  }
  ret(st, "string", style="string")
}

///|
fn token_comment(stream : Cursor, st : State) -> String? {
  let line = stream.string
  let from = stream.pos.max(0).min(line.length())
  match (stream.find_literal)("*/", from) {
    Some(end) => {
      stream.pos = end + 2
      st.tokenize = Base
    }
    None => stream.pos = line.length().max(stream.pos)
  }
  ret(st, "comment", style="comment")
}

///|
fn token_quasi(stream : Cursor, st : State) -> String? {
  stream.pos = stream.pos.max(0)
  let mut escaped = false
  while stream.pos < stream.string.length() {
    let c = stream.next()
    if !escaped && (c == Some('`') || (c == Some('$') && stream.eat('{'))) {
      st.tokenize = Base
      break
    }
    escaped = !escaped && c == Some('\\')
  }
  ret(st, "quasi", style="string-2", cont=stream.current())
}

///|
fn token_base(stream : Cursor, st : State) -> String? {
  let conf = st.conf
  let line = stream.string
  let pos = stream.pos
  let c = stream.next()
  match c {
    Some('"' | '\'' as q) => {
      st.tokenize = Str(q)
      return token_string(q, stream, st)
    }
    Some('.') if line.get(stream.pos) is Some('0'..<='9') => {
      stream.pos = exponent_end(
        line,
        @lexer.take_while(line, stream.pos, digit_or_separator),
      )
      return ret(st, "number", style="number")
    }
    Some('.') if stream.eat_prefix("..") =>
      return ret(st, "spread", style="meta")
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.') =>
      return ret(st, line[pos:pos + 1].to_owned())
    Some('=') if stream.eat('>') => return ret(st, "=>", style="operator")
    Some('0') if radix_end(line, stream.pos) is Some(end) => {
      stream.pos = end
      return ret(st, "number", style="number")
    }
    Some('0'..<='9') => {
      stream.pos = decimal_end(line, stream.pos)
      return ret(st, "number", style="number")
    }
    Some('/') => {
      if stream.eat('*') {
        st.tokenize = Comment
        return token_comment(stream, st)
      }
      if stream.eat('/') {
        stream.pos = line.length()
        return ret(st, "comment", style="comment")
      }
      if st.expression_allowed(
          stream.physical.data(),
          stream.physical.start_offset() + stream.pos - 1,
        ) {
        read_regexp(stream)
        return ret(st, "regexp", style="string-2")
      }
      ignore(stream.eat('='))
      return ret(st, "operator", style="operator", cont=stream.current())
    }
    Some('`') => {
      st.tokenize = Quasi
      return token_quasi(stream, st)
    }
    Some('#') if line.get(stream.pos) == Some('!') => {
      stream.pos = line.length()
      return ret(st, "meta", style="meta")
    }
    Some('#') if stream.eat_word(conf) =>
      return ret(st, "variable", style="property")
    _ => ()
  }
  if (c == Some('<') && stream.eat_prefix("!--")) ||
    (
      c == Some('-') &&
      stream.eat_prefix("->") &&
      stream.physical.start_offset() + (stream.whitespace_end)() >=
      @lexer.token_view(stream.physical, stream.start, stream.start).start_offset()
    ) {
    stream.pos = line.length()
    return ret(st, "comment", style="comment")
  }
  if operator_char(c) {
    if c != Some('>') || st.lexical.ty != ">" {
      if stream.eat('=') {
        if c is Some('!' | '=') {
          ignore(stream.eat('='))
        }
      } else if c is Some('<' | '>' | '*' | '+' | '-' | '|' | '&' | '?' as u) {
        ignore(stream.eat(u))
        if u == '>' {
          ignore(stream.eat(u))
        }
      }
    }
    if c == Some('?') && stream.eat('.') {
      return ret(st, ".")
    }
    return ret(st, "operator", style="operator", cont=stream.current())
  }
  if (conf.word_at)(line, pos) {
    ignore(stream.eat_word(conf))
    let word = stream.current()
    if st.last_type != "." {
      if keywords.get(word) is Some((ty, style)) {
        return ret(st, ty, style~, cont=word)
      }
      if word == "async" && async_follows(stream, slice_index(line, stream.pos)) {
        return ret(st, "async", style="keyword", cont=word)
      }
    }
    return ret(st, "variable", style="variable", cont=word)
  }
  None
}

///|
fn State::read_token(self : State, stream : Cursor) -> String? {
  if stream.pos == stream.line_start {
    if self.lexical.align is None {
      self.lexical.align = Some(false)
    }
    self.indented = (stream.indentation)()
    find_fat_arrow(stream, self)
  }
  if self.tokenize != Comment && stream.eat_space() {
    return None
  }
  let style = match self.tokenize {
    Base => token_base(stream, self)
    Comment => token_comment(stream, self)
    Quasi => token_quasi(stream, self)
    Str(q) => token_string(q, stream, self)
  }
  let conf = self.conf
  if conf.ty == "comment" {
    return style
  }
  self.last_type = if conf.ty == "operator" && conf.content is ("++" | "--") {
    "incdec"
  } else {
    conf.ty
  }
  parse_js(self, style, conf.ty, conf.content, stream)
}
