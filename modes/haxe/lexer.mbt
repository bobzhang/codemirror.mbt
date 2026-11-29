///|
priv struct Cursor {
  line : String
  mut start : Int32
  mut pos : Int32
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
fn Cursor::current(s : Cursor) -> String {
  let start = slice_index(s.line, s.start)
  let end = slice_index(s.line, s.pos).max(start)
  s.line.unsafe_view(start~, end~).to_owned()
}

///|
fn Cursor::eat_space(s : Cursor) -> Bool {
  if s.line.get(s.pos) is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
    true
  } else {
    false
  }
}

///|
fn Cursor::eat(s : Cursor, accept : (UInt16) -> Bool) -> Bool {
  if s.line.get(s.pos) is Some(c) && accept(c) {
    s.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::take(s : Cursor, accept : (UInt16) -> Bool) -> Unit {
  if s.pos >= 0 && s.pos < s.line.length() {
    s.pos = @lexer.take_while(s.line, s.pos, accept)
  }
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '%' | '=' | '<' | '>' | '!' | '?' | '|')
}

///|
fn Cursor::number_tail(s : Cursor) -> Unit {
  // The decimal subpattern can give back its last digit to avoid a second dot.
  let i = slice_index(s.line, s.pos)
  let mut j = @lexer.take_while(s.line, i, digit)
  if s.line.get(j) == Some('.') {
    let fraction = @lexer.take_while(s.line, j + 1, digit)
    if s.line.get(fraction) != Some('.') {
      j = fraction
    } else if fraction > j + 1 {
      j = fraction - 1
    }
  }
  if s.line.get(j) is Some('e' | 'E') {
    let after = j + (if s.line.get(j + 1) is Some('+' | '-') { 2 } else { 1 })
    let end = @lexer.take_while(s.line, after.min(s.line.length()), digit)
    if end > after {
      j = end
    }
  }
  s.pos += j - i
}

///|
fn quoted(s : Cursor, end : UInt16) -> Bool {
  let mut escaped = false
  for i = s.pos.max(0); i < s.line.length(); i = i + 1 {
    let c = s.line[i]
    if c == end && !escaped {
      s.pos = i + 1
      return true
    }
    escaped = !escaped && c == '\\'
  }
  if s.pos < s.line.length() {
    s.pos = s.line.length()
  }
  false
}

///|
fn run_tok(tok : Tok, s : Cursor, state : State) -> Ret {
  match tok {
    Base => token_base(s, state)
    Str(quote) => {
      if quoted(s, quote) {
        state.tokenize = Base
      }
      ret("string", style="string")
    }
    Comment => {
      let start = s.pos.clamp(min=0, max=s.line.length())
      if s.line.unsafe_view(start~, end=s.line.length()).find("*/") is Some(n) {
        s.pos = start + n + 2
        state.tokenize = Base
      } else if s.pos < s.line.length() {
        s.pos = s.line.length()
      }
      ret("comment", style="comment")
    }
  }
}

///|
fn token_base(s : Cursor, state : State) -> Ret {
  let start = s.pos
  let ch = s.line.get(start)
  if start < s.line.length() {
    s.pos += 1
  }
  match ch {
    Some('"' | '\'' as q) => {
      state.tokenize = Str(q)
      run_tok(state.tokenize, s, state)
    }
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.') =>
      ret(s.line.unsafe_view(start~, end=start + 1).to_owned())
    Some('0') if s.eat(c => c is ('x' | 'X')) => {
      s.take(c => digit(c) || c is ('a'..<='f' | 'A'..<='F'))
      ret("number", style="number")
    }
    Some('0'..<='9') => {
      s.number_tail()
      ret("number", style="number")
    }
    Some('-') if s.eat(digit) => {
      s.number_tail()
      ret("number", style="number")
    }
    Some('~') if state.re_allowed && s.eat(c => c == '/') => {
      ignore(quoted(s, '/'))
      s.take(c => c is ('g' | 'i' | 'm' | 's' | 'u'))
      ret("regexp", style="string-2")
    }
    Some('/') if s.eat(c => c == '*') => {
      state.tokenize = Comment
      run_tok(Comment, s, state)
    }
    Some('/') if s.eat(c => c == '/') => {
      s.pos = s.line.length()
      ret("comment", style="comment")
    }
    Some('#') => {
      s.pos = s.line.length()
      ret("conditional", style="meta")
    }
    Some('@') => {
      ignore(s.eat(c => c == ':'))
      s.take(@lexer.ascii_word)
      ret("metadata", style="meta")
    }
    Some(c) if c == '/' || operator(c) => {
      s.take(operator)
      ret("operator", content=s.current())
    }
    Some('A'..<='Z') => {
      s.take(c => @lexer.ascii_word(c) || c is ('<' | '>'))
      ret("type", style="variable-3", content=s.current())
    }
    _ => {
      s.take(@lexer.ascii_word)
      let word = s.current()
      match keyword(word) {
        Some((ty, style)) if state.kw_allowed => ret(ty, style~, content=word)
        _ => ret("variable", style="variable", content=word)
      }
    }
  }
}
