///|
priv enum Tok {
  Base
  DoubleQuoteString
  StringInterpolation
  MultiStringReturn
  HereStringInterpolation
  Comment
  Variable
  VariableWithBraces
  MultiString
}

///|
/// Where to return to after an interpolation: when the bracket nesting
/// is back at the saved level (None: immediately), and the tokenizer.
priv struct Return {
  nesting : Int32?
  tokenize : Tok
}

///|
struct State {
  return_stack : Array[Return]
  mut bracket_nesting : Int32
  mut tokenize : Tok
  mut start_quote : UInt16
  mut rewound_literal : (String, (Int32, String)?)?
}

///|
fn token_base(stream : Cursor, state : State) -> String? {
  match state.return_stack.last() {
    Some(parent) =>
      if (match parent.nesting {
          Some(n) => state.bracket_nesting == n
          None => true
        }) {
        state.tokenize = parent.tokenize
        ignore(state.return_stack.pop())
        return run(state.tokenize, stream, state)
      }
    None => ()
  }
  if stream.pos >= 0 {
    let spaces = @tokenizer.whitespace_end(stream.line, stream.pos)
    if spaces > stream.pos {
      stream.pos = spaces
      return None
    }
  }
  if stream.eat('(') {
    state.bracket_nesting += 1
    return Some("punctuation")
  }
  if stream.eat(')') {
    state.bracket_nesting -= 1
    return Some("punctuation")
  }
  let from = slice_from(stream.line, stream.pos)
  let token = if stream.pos < -stream.line.length() {
    // JS slice clamps every position before -length to the same offset.
    // Repeated callbacks there can otherwise rescan one long identifier.
    match state.rewound_literal {
      Some((line, result)) if physical_equal(line, stream.line) => result
      _ => {
        let result = literal(stream.line, from)
        state.rewound_literal = Some((stream.line, result))
        result
      }
    }
  } else {
    state.rewound_literal = None
    literal(stream.line, from)
  }
  if token is Some((end, style)) {
    stream.pos += end - from
    return Some(style)
  }
  let ch = stream.next()
  // single-quote string
  if ch == Some('\'') {
    return token_single_quote_string(stream, state)
  }
  if ch == Some('$') {
    return token_variable(stream, state)
  }
  // double-quote string
  if ch == Some('"') {
    return token_double_quote_string(stream, state)
  }
  if ch == Some('<') && stream.eat('#') {
    state.tokenize = Comment
    return token_comment(stream, state)
  }
  if ch == Some('#') {
    stream.pos = stream.line.length()
    return Some("comment")
  }
  if ch == Some('@') {
    let quote_match = stream.peek()
    if quote_match is Some('\'' | '"') {
      stream.pos += 1
    }
    if quote_match is Some('\'' | '"' as q) &&
      stream.pos >= stream.line.length() {
      state.tokenize = MultiString
      state.start_quote = q
      return token_multi_string(stream, state)
    } else if stream.pos >= stream.line.length() {
      return Some("error")
    } else if stream.peek() is Some('(' | '{') {
      return Some("punctuation")
    } else if stream.peek() is Some(c) && var_char(c) {
      // splatted variable
      return token_variable(stream, state)
    }
  }
  Some("error")
}

///|
fn token_single_quote_string(stream : Cursor, state : State) -> String? {
  while stream.peek() is Some(ch) {
    ignore(stream.next())
    if ch == '\'' && !stream.eat('\'') {
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("error")
}

///|
fn token_double_quote_string(stream : Cursor, state : State) -> String? {
  while stream.peek() is Some(ch) {
    if ch == '$' {
      state.tokenize = StringInterpolation
      return Some("string")
    }
    ignore(stream.next())
    if ch == '`' {
      ignore(stream.next())
      continue
    }
    if ch == '"' && !stream.eat('"') {
      state.tokenize = Base
      return Some("string")
    }
  }
  Some("error")
}

///|
fn token_interpolation(stream : Cursor, state : State, parent : Tok) -> String? {
  if stream.match_pair('$', '(') {
    state.return_stack.push({
      nesting: Some(state.bracket_nesting),
      tokenize: parent,
    })
    state.tokenize = Base
    state.bracket_nesting += 1
    Some("punctuation")
  } else {
    ignore(stream.next())
    state.return_stack.push({ nesting: None, tokenize: parent, })
    state.tokenize = Variable
    token_variable(stream, state)
  }
}

///|
fn token_comment(stream : Cursor, state : State) -> String? {
  let mut maybe_end = false
  while stream.next() is Some(ch) {
    if maybe_end && ch == '>' {
      state.tokenize = Base
      break
    }
    maybe_end = ch == '#'
  }
  Some("comment")
}

///|
fn token_variable(stream : Cursor, state : State) -> String? {
  let ch = stream.peek()
  if stream.eat('{') {
    state.tokenize = VariableWithBraces
    token_variable_with_braces(stream, state)
  } else if ch is Some(c) && var_char(c) {
    stream.pos = @lexer.take_while(stream.line, stream.pos, var_char)
    state.tokenize = Base
    Some("variable-2")
  } else {
    state.tokenize = Base
    Some("error")
  }
}

///|
fn token_variable_with_braces(stream : Cursor, state : State) -> String? {
  while stream.next() is Some(ch) {
    if ch == '}' {
      state.tokenize = Base
      break
    }
  }
  Some("variable-2")
}

///|
fn token_multi_string(stream : Cursor, state : State) -> String? {
  let quote = state.start_quote
  let at = slice_from(stream.line, stream.pos)
  if stream.pos == stream.origin &&
    stream.line.get(at) == Some(quote) &&
    stream.line.get(at + 1) == Some('@') {
    stream.pos += 2
    state.tokenize = Base
  } else if quote == '"' {
    while stream.pos < stream.line.length() {
      let ch = stream.peek()
      if ch == Some('$') {
        state.tokenize = HereStringInterpolation
        return Some("string")
      }
      ignore(stream.next())
      if ch == Some('`') {
        ignore(stream.next())
      }
    }
  } else {
    stream.pos = stream.line.length()
  }
  Some("string")
}

///|
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
  match tok {
    Base => token_base(stream, state)
    DoubleQuoteString => token_double_quote_string(stream, state)
    StringInterpolation => token_interpolation(stream, state, DoubleQuoteString)
    MultiStringReturn => {
      state.tokenize = MultiString
      state.start_quote = '"'
      token_multi_string(stream, state)
    }
    HereStringInterpolation =>
      token_interpolation(stream, state, MultiStringReturn)
    Comment => token_comment(stream, state)
    Variable => token_variable(stream, state)
    VariableWithBraces => token_variable_with_braces(stream, state)
    MultiString => token_multi_string(stream, state)
  }
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    return_stack: [],
    bracket_nesting: 0,
    tokenize: Base,
    start_quote: 0,
    rewound_literal: None,
  }
}

///|
/// Read the next physical line, retaining interpolation, comment and here-string state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let cursor : Cursor = { line, pos: 0, origin: 0, }
  @lexer.spans_from_code_units(line, pos => {
    cursor.pos = pos
    let style = run(self.tokenize, cursor, self)
    // An interpolated string can hand a dollar sign to the next callback.
    // The interpolation reader consumes it, including in a here-string.
    if cursor.pos == pos {
      let style = run(self.tokenize, cursor, self)
      (cursor.pos, style)
    } else {
      (cursor.pos, style)
    }
  })
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  origin : Int32,
) -> (Int32, String?) {
  let cursor : Cursor = { line, pos, origin, }
  let style = run(self.tokenize, cursor, self)
  (cursor.pos, style)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, return_stack: self.return_stack.copy(), }
}
