///|
priv enum Tok {
  Base
  Literal(UInt16?, Bool)
  EscapeConstant
  Comment(Int32)
}

///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  col : Int32
  close : UInt16
  mut align : Bool?
}

///|
pub struct State {
  priv conf : Conf
  priv mut tokenize : Tok
  priv mut context : Ctx?
}

///|
fn State::read(self : State, s : Cursor) -> String? {
  if s.pos == s.line_start && self.context is Some(c) && c.align is None {
    c.align = Some(false)
  }
  if self.tokenize is Base && s.eat_space() {
    return None
  }
  let style = match self.tokenize {
    Base => self.base(s)
    Literal(q, esc) => self.literal(s, q, esc)
    EscapeConstant => {
      let quote = s.next()
      self.tokenize = Literal(quote, true)
      self.literal(s, quote, true)
    }
    Comment(depth) => self.comment(s, depth)
  }
  if style == Some("comment") {
    return style
  }
  if self.context is Some(c) && c.align is None {
    c.align = Some(true)
  }
  if s.current_length() == 1 {
    let ch = s.line[slice_index(s.line, s.start)]
    if ch is ('(' | '[') {
      self.context = Some({
        prev: self.context,
        indent: (s.indentation)(),
        col: (s.column)(),
        close: if ch == '(' {
          ')'
        } else {
          ']'
        },
        align: None,
      })
    } else if self.context is Some(c) && ch == c.close {
      self.context = c.prev
    }
  }
  style
}

///|
fn State::base(self : State, s : Cursor) -> String? {
  let conf = self.conf
  let support = conf.support
  let at = s.pos
  let ch = s.next()
  let key = match ch {
    Some(c) => c.to_int()
    None => -1
  }
  if s.foreign_hook is Some(call) && call(s, key) is Some(style) {
    return style
  }
  if conf.hooks.get(key) is Some(hook) {
    match hook {
      Variable => return variable(s)
      Identifier(quote) => return identifier(s, quote)
      Client => return client(s)
    }
  }
  if support.has("hexNumber") &&
    (
      (ch == Some('0') && s.prefix(Hex)) ||
      (ch is Some('x' | 'X') && s.prefix(HexString))
    ) {
    return Some("number")
  }
  if support.has("binaryNumber") &&
    (
      (ch is Some('b' | 'B') && s.prefix(BinString)) ||
      (ch == Some('0') && s.prefix(Bin))
    ) {
    return Some("number")
  }
  if ch is Some('0'..<='9') {
    ignore(s.prefix(Number))
    let next = slice_index(s.line, s.pos)
    if support.has("decimallessFloat") &&
      s.line.get(next) == Some('.') &&
      s.line.get(next + 1) != Some('.') {
      s.pos += 1
    }
    return Some("number")
  }
  if ch == Some('?') &&
    (s.eat_space() || s.pos >= s.line.length() || s.eat(';')) {
    return Some("variable-3")
  }
  if ch == Some('\'') || (ch == Some('"') && support.has("doubleQuote")) {
    self.tokenize = Literal(ch, false)
    return self.literal(s, ch, false)
  }
  if (
      (support.has("nCharCast") && ch is Some('n' | 'N')) ||
      (support.has("charsetCast") && ch == Some('_') && s.prefix(Charset))
    ) &&
    s.line.get(s.pos) is Some('\'' | '"') {
    return Some("keyword")
  }
  if support.has("escapeConstant") &&
    ch is Some('e' | 'E') &&
    (
      s.line.get(s.pos) == Some('\'') ||
      (s.line.get(s.pos) == Some('"') && support.has("doubleQuote"))
    ) {
    self.tokenize = EscapeConstant
    return Some("keyword")
  }
  if (support.has("commentSlashSlash") && ch == Some('/') && s.eat('/')) ||
    (support.has("commentHash") && ch == Some('#')) ||
    (
      ch == Some('-') &&
      s.eat('-') &&
      (!support.has("commentSpaceRequired") || s.eat(' '))
    ) {
    s.pos = s.line.length()
    return Some("comment")
  }
  if ch == Some('/') && s.eat('*') {
    self.tokenize = Comment(1)
    return self.comment(s, 1)
  }
  if ch == Some('.') {
    if support.has("zerolessFloat") && s.prefix(Zeroless) {
      return Some("number")
    }
    if s.prefix(Dots) {
      return None
    }
    if s.prefix(Member) {
      return Some("variable-2")
    }
    return None
  }
  if (conf.operator_chars)(s.line, at) {
    ignore(s.eat_while(conf.operator_chars))
    return Some("operator")
  }
  if (conf.brackets)(s.line, at) {
    return Some("bracket")
  }
  if (conf.punctuation)(s.line, at) {
    ignore(s.eat_while(conf.punctuation))
    return Some("punctuation")
  }
  if ch == Some('{') && (s.prefix(OdbcSingle) || s.prefix(OdbcDouble)) {
    return Some("number")
  }
  ignore(s.eat_while(word_unit))
  let word = (s.lowercase)(s.start, s.pos)
  if conf.date_sql.has(word) && (s.prefix(DateSingle) || s.prefix(DateDouble)) {
    return Some("number")
  }
  if conf.atoms.has(word) {
    Some("atom")
  } else if conf.builtin.has(word) {
    Some("type")
  } else if conf.keywords.has(word) {
    Some("keyword")
  } else if conf.client.has(word) {
    Some("builtin")
  } else {
    None
  }
}

///|
fn State::literal(
  self : State,
  s : Cursor,
  quote : UInt16?,
  escapes : Bool,
) -> String? {
  let mut escaped = false
  while s.pos < s.line.length() {
    let ch = s.next()
    if ch == quote && !escaped {
      self.tokenize = Base
      break
    }
    escaped = (self.conf.backslash_string_escapes || escapes) &&
      !escaped &&
      ch == Some('\\')
  }
  Some("string")
}

///|
fn State::comment(self : State, s : Cursor, depth : Int32) -> String? {
  let at = slice_index(s.line, s.pos)
  let mut i = at
  while i + 1 < s.line.length() && !line_break(s.line[i]) {
    if s.line[i] == '/' && s.line[i + 1] == '*' {
      s.pos += i - at + 2
      self.tokenize = Comment(depth + 1)
      return Some("comment")
    }
    if s.line[i] == '*' && s.line[i + 1] == '/' {
      s.pos += i - at + 2
      self.tokenize = if depth > 1 { Comment(depth - 1) } else { Base }
      return Some("comment")
    }
    i += 1
  }
  s.pos = s.line.length()
  Some("comment")
}

///|
fn identifier(s : Cursor, quote : UInt16) -> String? {
  while s.pos < s.line.length() {
    if s.next() == Some(quote) && !s.eat(quote) {
      return Some("variable-2")
    }
  }
  s.pos -= s.current_length() - 1
  if s.eat_while(word_unit) {
    Some("variable-2")
  } else {
    None
  }
}

///|
fn variable(s : Cursor) -> String? {
  if s.eat('@') {
    for prefix in ["session.", "local.", "global."] {
      ignore(s.literal(prefix))
    }
  }
  if s.line.get(s.pos) is Some('\'' | '"' | '`' as quote) {
    s.pos += 1
    let at = slice_index(s.line, s.pos)
    let mut i = at
    let mut end = at
    while i < s.line.length() && !line_break(s.line[i]) {
      if s.line[i] == quote {
        end = i + 1
      }
      i += 1
    }
    s.pos += end - at
    return Some("variable-2")
  }
  if s.prefix(Variable) {
    Some("variable-2")
  } else {
    None
  }
}

///|
fn client(s : Cursor) -> String? {
  if s.eat('N') {
    Some("atom")
  } else if s.prefix(Client) {
    Some("variable-2")
  } else {
    None
  }
}

///|
/// Predict indentation for an open parenthesis or bracket.
pub fn State::indent(self : State, after : String) -> Int32? {
  guard self.context is Some(c) else { return None }
  let closing = after.get(0) == Some(c.close)
  if c.align == Some(true) {
    Some(c.col + (if closing { 0 } else { 1 }))
  } else {
    Some(c.indent + (if closing { 0 } else { self.conf.indent_unit }))
  }
}
