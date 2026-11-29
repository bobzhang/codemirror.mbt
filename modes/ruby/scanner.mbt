///|
priv struct Input {
  line : String
  mut start : Int32
  mut pos : Int32
  line_start : Int32
  mut punc : String?
}

///|
fn slice_index(line : String, n : Int32) -> Int32 {
  if n < 0 {
    (line.length() + n).max(0)
  } else {
    n.min(line.length())
  }
}

///|
fn Input::current(self : Input) -> StringView {
  let end = slice_index(self.line, self.pos)
  self.line.unsafe_view(start=slice_index(self.line, self.start).min(end), end~)
}

///|
fn Input::next(self : Input) -> UInt16? {
  let unit = self.line.get(self.pos)
  if self.pos < self.line.length() {
    self.pos += 1
  }
  unit
}

///|
fn Input::eat(self : Input, unit : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(unit) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Input::eat_if(self : Input, accept : (UInt16) -> Bool) -> UInt16? {
  if self.line.get(self.pos) is Some(c) && accept(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
fn Input::take(self : Input, accept : (UInt16) -> Bool) -> Bool {
  let from = self.pos
  if from >= 0 && from < self.line.length() {
    self.pos = @lexer.take_while(self.line, from, accept)
  }
  self.pos > from
}

///|
fn Input::literal(self : Input, s : String) -> Bool {
  let from = slice_index(self.line, self.pos)
  let end = slice_index(self.line, self.pos + s.length())
  if end - from == s.length() && self.line.unsafe_view(start=from, end~) == s[:] {
    self.pos += s.length()
    true
  } else {
    false
  }
}

///|
fn ident_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c.to_int() >= 0xa1
}

///|
fn ident_unit(c : UInt16) -> Bool {
  ident_start(c) || c is ('0'..<='9')
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('='
  | '+'
  | '-'
  | '/'
  | '*'
  | ':'
  | '.'
  | '^'
  | '%'
  | '<'
  | '>'
  | '~'
  | '|')
}

///|
fn regexp_ahead(line : String, from : Int32) -> Bool {
  let mut depth = 0
  let mut escaped = false
  for i in from.max(0)..<line.length() {
    let c = line[i]
    if escaped {
      escaped = false
      continue
    }
    match c {
      '[' | '{' | '(' => depth += 1
      ']' | '}' | ')' => {
        depth -= 1
        if depth < 0 {
          return false
        }
      }
      '/' if depth == 0 => return true
      '\\' => escaped = true
      _ => ()
    }
  }
  false
}

///|
fn Input::heredoc(self : Input) -> String? {
  let line = self.line
  let from = self.pos
  guard line.get(from) == Some('<') && line.get(from + 1) is Some('-' | '~') else {
    return None
  }
  let name = if line.get(from + 2) is Some('`' | '"' | '\'') {
    from + 3
  } else {
    from + 2
  }
  guard line.get(name) is Some('a'..<='z' | 'A'..<='Z' | '_' | '?') else {
    return None
  }
  let end = @lexer.take_while(line, name + 1, @lexer.ascii_word)
  let after = if line.get(end) is Some('`' | '"' | '\'') {
    end + 1
  } else {
    end
  }
  if line.get(after) == Some(';') {
    self.pos = after + 1
  } else if after == line.length() {
    self.pos = after
  } else {
    return None
  }
  Some(line[name:end].to_owned())
}

///|
fn digits(c : UInt16) -> Bool {
  c is ('0'..<='9' | '_')
}

///|
fn Input::decimal(self : Input) -> Unit {
  ignore(self.take(digits))
  if self.line.get(self.pos) == Some('.') &&
    self.line.get(self.pos + 1) is Some(c) &&
    digits(c) {
    self.pos += 2
    ignore(self.take(digits))
  }
  if self.line.get(self.pos) is Some('e' | 'E') {
    let d = if self.line.get(self.pos + 1) is Some('+' | '-') {
      self.pos + 2
    } else {
      self.pos + 1
    }
    if self.line.get(d) is Some(c) && digits(c) {
      self.pos = @lexer.take_while(self.line, d + 1, digits)
    }
  }
}

///|
fn State::chain(self : State, phase : Tok, i : Input) -> String? {
  self.tokenize.push(phase)
  self.scan(phase, i)
}

///|
fn State::scan(self : State, phase : Tok, i : Input) -> String? {
  match phase {
    Base => self.base(i)
    BaseOnce(called) =>
      if called.val {
        ignore(self.tokenize.pop())
        self.scan(self.top(), i)
      } else {
        called.val = true
        self.base(i)
      }
    BaseUntilBrace(depth) => {
      let p = self.tokenize.length() - 1
      match i.line.get(i.pos) {
        Some('}') if depth == 1 => {
          ignore(self.tokenize.pop())
          return self.scan(self.top(), i)
        }
        Some('}') => self.tokenize[p] = BaseUntilBrace(depth - 1)
        Some('{') => self.tokenize[p] = BaseUntilBrace(depth + 1)
        _ => ()
      }
      self.base(i)
    }
    HereDoc(phrase) => {
      ignore(i.take(@tokenizer.is_space))
      if i.literal(phrase) {
        ignore(self.tokenize.pop())
      } else {
        i.pos = i.line.length()
      }
      Some("string")
    }
    BlockComment => {
      if i.pos == i.line_start && i.literal("=end") && i.pos >= i.line.length() {
        ignore(self.tokenize.pop())
      }
      i.pos = i.line.length()
      Some("comment")
    }
    Quoted(quote, style, embed, unescaped) => {
      if self.context.type_ == "read-quoted-paused" {
        self.context = self.context.prev.unwrap()
        ignore(i.eat('}'))
      }
      let mut escaped = false
      while i.pos < i.line.length() {
        let c = i.next()
        if c == Some(quote) && (unescaped || !escaped) {
          ignore(self.tokenize.pop())
          break
        }
        if embed && c == Some('#') && !escaped {
          if i.eat('{') {
            if quote == '}' {
              self.context = {
                prev: Some(self.context),
                type_: "read-quoted-paused",
                indented: 0,
              }
            }
            self.tokenize.push(BaseUntilBrace(1))
            break
          } else if i.line.get(i.pos) is Some('@' | '$') {
            self.tokenize.push(BaseOnce(Ref(false)))
            break
          }
        }
        escaped = !escaped && c == Some('\\')
      }
      Some(style)
    }
  }
}

///|
fn State::base(self : State, i : Input) -> String? {
  if i.pos == i.line_start && i.literal("=begin") && i.pos >= i.line.length() {
    self.tokenize.push(BlockComment)
    return Some("comment")
  }
  if i.take(@tokenizer.is_space) {
    return None
  }
  match i.next() {
    Some('`' | '\'' | '"' as q) =>
      self.chain(Quoted(q, "string", q != '\'', false), i)
    Some('/') if regexp_ahead(i.line, i.pos) =>
      self.chain(Quoted('/', "string-2", true, false), i)
    Some('/') => Some("operator")
    Some('%') => {
      let kind = i.eat_if(c => c is ('s' | 'W' | 'Q' | 'r' | 'w' | 'x' | 'q'))
      let style = match kind {
        Some('s') => "atom"
        Some('r') => "string-2"
        _ => "string"
      }
      let embed = !(kind is Some('w' | 'x' | 'q'))
      match
        i.eat_if(c => {
          !@lexer.ascii_word(c) && !@tokenizer.is_space(c) && c != '='
        }) {
        Some(d) => {
          let close : UInt16 = match d {
            '[' => ']'
            '{' => '}'
            '(' => ')'
            _ => d
          }
          self.chain(Quoted(close, style, embed, true), i)
        }
        None => Some("operator")
      }
    }
    Some('#') => {
      i.pos = i.line.length()
      Some("comment")
    }
    Some('<') if i.heredoc() is Some(phrase) => self.chain(HereDoc(phrase), i)
    Some('0') => {
      if i.eat('x') {
        ignore(i.take(c => c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')))
      } else if i.eat('b') {
        ignore(i.take(c => c is ('0' | '1')))
      } else {
        ignore(i.take(c => c is ('0'..<='7')))
      }
      Some("number")
    }
    Some('1'..<='9') => {
      i.decimal()
      Some("number")
    }
    Some('?') => {
      while i.line.get(i.pos) == Some('\\') &&
            i.line.get(i.pos + 1) is Some('C' | 'M') &&
            i.line.get(i.pos + 2) == Some('-') {
        i.pos += 3
      }
      if i.eat('\\') {
        ignore(i.take(@lexer.ascii_word))
      } else {
        ignore(i.next())
      }
      Some("string")
    }
    Some(':') => {
      if i.eat_if(c => c is ('\'' | '"')) is Some(q) {
        return self.chain(Quoted(q, "atom", q == '"', false), i)
      }
      if i.eat_if(c => c is ('<' | '>')) is Some(_) {
        ignore(i.eat_if(c => c is ('<' | '>')))
        return Some("atom")
      }
      if i.eat_if(c => c is ('+' | '-' | '*' | '/' | '&' | '|' | ':' | '!'))
        is Some(_) {
        return Some("atom")
      }
      if i.eat_if(c => ident_start(c) || c is ('$' | '@')) is Some(_) {
        ignore(i.take(c => ident_unit(c) || c == '$'))
        ignore(i.eat_if(c => c is ('?' | '!' | '=')))
        return Some("atom")
      }
      Some("operator")
    }
    Some('@') => {
      let next = if i.line.get(i.pos) == Some('@') { i.pos + 1 } else { i.pos }
      if i.line.get(next) is Some(c) && ident_start(c) {
        i.pos = next + 1
        ignore(i.eat('@'))
        ignore(i.take(ident_unit))
        return Some("variable-2")
      }
      None
    }
    Some('$') => {
      if i.eat_if(c => c is ('A'..<='Z' | 'a'..<='z' | '_')) is Some(_) {
        ignore(i.take(@lexer.ascii_word))
      } else if i.eat_if(c => c is ('0'..<='9')) is Some(_) {
        ignore(i.eat_if(c => c is ('0'..<='9')))
      } else {
        ignore(i.next())
      }
      Some("variable-3")
    }
    Some(c) if ident_start(c) => {
      ignore(i.take(ident_unit))
      ignore(i.eat_if(c => c is ('?' | '!')))
      if i.eat(':') {
        Some("atom")
      } else {
        Some("ident")
      }
    }
    Some('|') if self.var_list || self.last_tok is Some("{" | "do") => {
      i.punc = Some("|")
      None
    }
    Some('(' | ')' | '[' | ']' | '{' | '}' | '\\' | ';' as c) => {
      i.punc = Some(c.to_char().unwrap().to_string())
      None
    }
    Some('-') if i.eat('>') => Some("arrow")
    Some(c) if operator(c) => {
      let more = i.take(operator)
      if c == '.' && !more {
        i.punc = Some(".")
      }
      Some("operator")
    }
    _ => None
  }
}
