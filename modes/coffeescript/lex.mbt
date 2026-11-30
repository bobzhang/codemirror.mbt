///|
fn ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_' | '$')
}

///|
fn word(line : StringView, pos : Int32) -> String {
  // All reserved words fit in ten units. A longer ASCII word cannot match.
  guard line.get(pos) is Some('a'..<='z' | 'A'..<='Z') else { return "" }
  let mut end = pos + 1
  while line.get(end) is Some(u) && @lexer.ascii_word(u) {
    guard end - pos < 10 else { return "" }
    end += 1
  }
  line[pos:end].to_owned()
}

///|
fn is_indent_word(w : String) -> Bool {
  w
  is ("for"
  | "while"
  | "loop"
  | "if"
  | "unless"
  | "else"
  | "switch"
  | "try"
  | "catch"
  | "finally"
  | "class")
}

///|
fn indent_keyword(line : StringView, pos : Int32) -> Int32 {
  let w = word(line, pos)
  if is_indent_word(w) {
    w.length()
  } else {
    0
  }
}

///|
fn Cursor::operator(self : Cursor, pos : Int32, c : UInt16) -> Bool {
  let next = self.line.get(pos + 1)
  let n = match c {
    '-' if next == Some('>') => 2
    '=' if next == Some('>') || next == Some('=') => 2
    '+' | '-' | '*' | '/' =>
      if next == Some(c) || next == Some('=') {
        2
      } else {
        1
      }
    '!' | '%' | '&' | '|' | '^' => if next == Some('=') { 2 } else { 1 }
    '<' | '>' => {
      let middle = if next == Some('>') || (c == '<' && next == Some('<')) {
        2
      } else {
        1
      }
      if self.line.get(pos + middle) == Some('=') {
        middle + 1
      } else {
        middle
      }
    }
    '~' | '?' => 1
    'o' if next == Some('r') && self.line.get(pos + 2) == Some('=') => 3
    'a' if next == Some('n') &&
      self.line.get(pos + 2) == Some('d') &&
      self.line.get(pos + 3) == Some('=') => 4
    _ => 0
  }
  self.pos += n
  n > 0
}

///|
priv enum NumberPart {
  Fraction
  Point
  LeadingDot
  Hex
  Decimal
  Zero
}

///|
fn Cursor::number_part(self : Cursor, kind : NumberPart) -> Bool {
  let pos = self.suffix_start()
  let line = self.line
  let start = if line.get(pos) == Some('-') { pos + 1 } else { pos }
  guard line.get(start) is Some('0'..<='9' | '.') else { return false }
  let tail = line[start:]
  let end = match kind {
    Fraction =>
      lexmatch tail with longest {
        (re"^[0-9]*[.][0-9]+([eE][+\-]?[0-9]+)?" as n, after=_) => n.length()
        _ => 0
      }
    Point =>
      lexmatch tail with longest {
        (re"^[0-9]+[.][0-9]*" as n, after=_) => n.length()
        _ => 0
      }
    LeadingDot =>
      lexmatch tail with longest {
        (re"^[.][0-9]+" as n, after=_) => n.length()
        _ => 0
      }
    Hex =>
      lexmatch tail with longest {
        (re"^0[xX][0-9a-fA-F]+" as n, after=_) => n.length()
        _ => 0
      }
    Decimal =>
      lexmatch tail with longest {
        (re"^[1-9][0-9]*(e[+\-]?[0-9]+)?" as n, after=_) => n.length()
        _ => 0
      }
    Zero =>
      if line[start] == '0' &&
        !(line.get(start + 1) is Some('0'..<='9' | 'x' | 'X')) {
        1
      } else {
        0
      }
  }
  if end == 0 {
    false
  } else {
    self.pos += start - pos + end
    true
  }
}

///|
fn Cursor::number(self : Cursor) -> Bool {
  // Upstream's separate regexes try successive pieces at the new position.
  let a = self.number_part(Fraction)
  let b = self.number_part(Point)
  let c = self.number_part(LeadingDot)
  if a || b || c {
    if self.line.get(self.pos) == Some('.') {
      self.pos -= 1
    }
    return true
  }
  let h = self.number_part(Hex)
  let d = self.number_part(Decimal)
  let z = self.number_part(Zero)
  h || d || z
}

///|
fn token_base(stream : Cursor, state : State) -> String? {
  if stream.sol() {
    if state.scope.align is None {
      state.scope.align = Some(false)
    }
    let scope_offset = state.scope.offset
    if stream.eat_space() {
      let indent = (stream.indentation)()
      if indent > scope_offset && state.scope.type_ == "coffee" {
        return Some("indent")
      }
      if indent < scope_offset {
        return Some("dedent")
      }
      return None
    }
    if scope_offset > 0 {
      ignore(dedent(stream, state))
    }
  }
  if stream.eat_space() {
    return None
  }
  let line = stream.line
  if stream.match_str("####") {
    stream.pos = line.length()
    return Some("comment")
  }
  if stream.match_str("###") {
    state.tokenize = LongComment
    return run(LongComment, stream, state)
  }
  if line.get(stream.pos) == Some('#') {
    stream.pos = line.length()
    return Some("comment")
  }
  let pos = stream.suffix_start()
  guard line.get(pos) is Some(c) else {
    stream.advance()
    return Some("error")
  }
  if c is ('0'..<='9' | '.' | '-') && stream.number() {
    return Some("number")
  }
  if c is ('"' | '\'' | '/') {
    let n = if line.get(pos + 1) == Some(c) && line.get(pos + 2) == Some(c) {
      3
    } else {
      1
    }
    stream.pos += n
    let delimiter = stream.current()
    let regex = c == '/'
    let body = stream.suffix_start()
    let closing_slash = regex &&
      delimiter == "/" &&
      line.get(
        @lexer.take_while_view(line, body, x => {
          !(x is ('/' | '\n' | '\r' | '\u{2028}' | '\u{2029}'))
        }),
      ) ==
      Some('/')
    if !regex || delimiter != "/" || closing_slash {
      let t = Str(delimiter, regex, {
        val: if regex {
          "string-2"
        } else {
          "string"
        },
      })
      state.tokenize = t
      return run(t, stream, state)
    }
    stream.pos -= 1
  }
  // A division fallback rewinds one unit even after a three-slash prefix.
  // Continue all remaining lexical alternatives at that resulting cursor.
  let pos = stream.suffix_start()
  guard line.get(pos) is Some(c) else {
    stream.advance()
    return Some("error")
  }
  if stream.operator(pos, c) {
    return Some("operator")
  }
  let w = word(line, pos)
  if w
    is ("and" | "or" | "not" | "is" | "isnt" | "in" | "instanceof" | "typeof") {
    stream.pos += w.length()
    return Some("operator")
  }
  if c
    is ('(' | ')' | '[' | ']' | '{' | '}' | ',' | ':' | '`' | '=' | ';' | '.') {
    let len = if c == '.' && line.get(pos + 1) == Some('.') {
      if line.get(pos + 2) == Some('.') {
        3
      } else {
        2
      }
    } else {
      1
    }
    stream.pos += len
    return Some("punctuation")
  }
  if w
    is ("Infinity"
    | "NaN"
    | "undefined"
    | "null"
    | "true"
    | "false"
    | "on"
    | "off"
    | "yes"
    | "no") {
    stream.pos += w.length()
    return Some("atom")
  }
  let start = if c == '@' { pos + 1 } else { pos }
  let ident = if line.get(start) is Some(first) && ident_start(first) {
    @lexer.take_while_view(line, start + 1, u => {
      @lexer.ascii_word(u) || u == '$'
    }) -
    pos
  } else {
    0
  }
  if ident > 0 && (c == '@' || state.prop) {
    stream.pos += ident
    return Some("property")
  }
  if is_indent_word(w) ||
    w
    is ("break"
    | "by"
    | "continue"
    | "debugger"
    | "delete"
    | "do"
    | "of"
    | "new"
    | "return"
    | "then"
    | "this"
    | "throw"
    | "when"
    | "until"
    | "extends") {
    stream.pos += w.length()
    return Some("keyword")
  }
  if c == '@' && line.get(pos + 1) is Some(u) && @lexer.ascii_word(u) {
    stream.pos += 1
    return Some("keyword")
  }
  if ident > 0 {
    stream.pos += ident
    return Some("variable")
  }
  stream.advance()
  Some("error")
}

///|
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
  let line = stream.line
  match tok {
    Base => token_base(stream, state)
    Str(delimiter, singleline, outclass) => {
      while !stream.eol() {
        if stream.pos >= 0 {
          stream.pos = @lexer.take_while_view(line, stream.pos, c => {
            !(c is ('\'' | '"' | '/' | '\\'))
          })
        }
        if stream.eat('\\') {
          if !stream.eol() {
            stream.pos += 1
          }
          if singleline && stream.eol() {
            return Some(outclass.val)
          }
        } else if stream.match_str(delimiter) {
          state.tokenize = Base
          return Some(outclass.val)
        } else if !stream.eol() {
          stream.advance()
        }
      }
      if singleline {
        if state.single_line_string_errors {
          outclass.val = "error"
        } else {
          state.tokenize = Base
        }
      }
      Some(outclass.val)
    }
    LongComment => {
      while !stream.eol() {
        if stream.pos >= 0 {
          stream.pos = @lexer.take_while_view(line, stream.pos, c => c != '#')
        }
        if stream.match_str("###") {
          state.tokenize = Base
          break
        }
        if stream.pos < 0 {
          stream.advance()
        } else {
          stream.pos = @lexer.take_while_view(line, stream.pos, c => c == '#')
        }
      }
      Some("comment")
    }
  }
}
