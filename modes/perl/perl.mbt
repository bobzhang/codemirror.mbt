///|
priv enum Tok {
  Perl
  Delimited(UInt16?, String, Bool, Bool)
  NextPart(UInt16, String, Bool)
  UntilLine(FixedArray[UInt16])
}

///|
pub struct State {
  priv mut tokenize : Tok
}

///|
/// Quote-like lookahead leaves the last code unit available to the delimiter scanner.
fn eat_suffix(stream : Cursor, c : Int32) -> Unit {
  let x = stream.pos + c
  let y = stream.string.length() - 1
  if x <= 0 {
    stream.pos = 0
  } else if x >= y {
    stream.pos = y
  } else {
    stream.pos = x
  }
}

///|
fn run(tok : Tok, stream : Cursor, state : State) -> String? {
  match tok {
    Perl => token_perl(stream, state)
    Delimited(close, style, twice, tail) => {
      let mut escaped = false
      while stream.next() is Some(c) {
        if close == Some(c) && !escaped {
          if twice {
            state.tokenize = NextPart(c, style, tail)
          } else {
            if tail {
              ignore(stream.skip(rx_modifier))
            }
            state.tokenize = Perl
          }
          break
        }
        escaped = !escaped && c == '\\'
      }
      Some(style)
    }
    NextPart(close, style, tail) =>
      if stream.eat_space() {
        None
      } else {
        token_chain(stream, state, Some(close), style, tail~)
      }
    UntilLine(string) => {
      if stream.string.length() == string.length() &&
        (for i in 0..<string.length() {
          if stream.string[i] != string[i] {
            break false
          }
        } nobreak {
          true
        }) {
        state.tokenize = Perl
      }
      stream.pos = stream.string.length()
      Some("string")
    }
  }
}

///|
fn token_chain(
  stream : Cursor,
  state : State,
  close : UInt16?,
  style : String,
  twice~ : Bool = false,
  tail~ : Bool = false,
) -> String? {
  state.tokenize = Delimited(close, style, twice, tail)
  run(state.tokenize, stream, state)
}

///|
fn until_line(stream : Cursor, state : State, string : StringView) -> String? {
  // A saved marker can outlive a large source line. Copy exactly its units,
  // including any partial scalar supplied by an enclosing mode.
  state.tokenize = UntilLine(FixedArray::makei(string.length(), i => string[i]))
  run(state.tokenize, stream, state)
}

///|
fn closer(c : UInt16) -> UInt16? {
  match c {
    '(' => Some(')')
    '[' => Some(']')
    '{' => Some('}')
    '<' => Some('>')
    _ => None
  }
}

///|
/// The `qx`, `qq`, `qw` and `qr` forms: the delimiter is the character
/// after the second letter.
fn quote_like(
  stream : Cursor,
  state : State,
  style : String,
  tail : Bool,
) -> String?? {
  let c = stream.look(1)
  match closer(c) {
    Some(close) => {
      eat_suffix(stream, 2)
      return Some(token_chain(stream, state, Some(close), style, tail~))
    }
    None => ()
  }
  if delim(c) {
    eat_suffix(stream, 1)
    return Some(token_chain(stream, state, stream.eat(c), style, tail~))
  }
  None
}

///|
/// The `s`, `y` and `tr` forms, which take two delimited parts.
fn substitution_like(stream : Cursor, state : State) -> String?? {
  match stream.eat_if(q_delim) {
    Some(c) =>
      Some(
        token_chain(
          stream,
          state,
          Some(closer(c).unwrap_or(c)),
          "string-2",
          twice=true,
          tail=true,
        ),
      )
    None => None
  }
}

///|
fn word_style(c : Int32, l : UInt16) -> String {
  if l != ':' {
    match c {
      1 => "keyword"
      2 => "def"
      3 => "atom"
      4 => "operator"
      5 => "variable-2"
      _ => "meta"
    }
  } else {
    "meta"
  }
}

///|
fn token_perl(stream : Cursor, state : State) -> String? {
  if stream.eat_space() {
    return None
  }
  let from = stream.slice_pos()
  if number_end(stream.string, from) is Some(end) {
    stream.pos += end - from
    return Some("number")
  }
  if literal_at(stream.string, from, "<<") &&
    stream.string.get(from + 2) is Some(c) &&
    ident_start(c) {
    stream.pos += 2
    // NOTE: <<SOMETHING\n...\nSOMETHING\n
    ignore(stream.skip(word))
    return until_line(stream, state, stream.after_prefix(2))
  }
  if stream.pos == stream.origin &&
    literal_at(stream.string, from, "=item") &&
    !(stream.string.get(from + 5) is Some(c) && word(c)) {
    stream.pos += 5
    // NOTE: \n=item...\n=cut\n
    return until_line(stream, state, "=cut")
  }
  let ch = stream.next().unwrap_or(0xFFFF)
  if ch == '"' || ch == '\'' {
    // NOTE: ' or " or <<'SOMETHING'\n...\nSOMETHING\n or <<"SOMETHING"\n...\nSOMETHING\n
    let prefix = (stream.pos - 3).max(0)
    if literal_at(stream.string, prefix, "<<") &&
      stream.string.get(prefix + 2) == Some(ch) {
      let p = stream.pos
      ignore(stream.skip(word))
      let n = stream.after_prefix(1)
      if !n.is_empty() && stream.eat(ch) is Some(_) {
        return until_line(stream, state, n)
      }
      stream.pos = p
    }
    return token_chain(stream, state, Some(ch), "string")
  }
  if ch == 'q' {
    let c = stream.look(-2)
    if !word(c) {
      let c = stream.look(0)
      if c == 'x' {
        match quote_like(stream, state, "string-2", true) {
          Some(r) => return r
          None => ()
        }
      } else if c == 'q' {
        match quote_like(stream, state, "string", false) {
          Some(r) => return r
          None => ()
        }
      } else if c == 'w' {
        match quote_like(stream, state, "bracket", false) {
          Some(r) => return r
          None => ()
        }
      } else if c == 'r' {
        match quote_like(stream, state, "string-2", true) {
          Some(r) => return r
          None => ()
        }
      } else if q_delim(c) {
        match closer(c) {
          Some(close) => {
            eat_suffix(stream, 1)
            return token_chain(stream, state, Some(close), "string")
          }
          None => ()
        }
        if delim(c) {
          return token_chain(stream, state, stream.eat(c), "string")
        }
      }
    }
  }
  if ch == 'm' {
    let c = stream.look(-2)
    if !word(c) {
      match stream.eat_if(q_delim) {
        Some(c) => {
          if delim(c) {
            return token_chain(stream, state, Some(c), "string-2", tail=true)
          }
          match closer(c) {
            Some(close) =>
              return token_chain(
                stream,
                state,
                Some(close),
                "string-2",
                tail=true,
              )
            None => ()
          }
        }
        None => ()
      }
    }
  }
  if ch == 's' || ch == 'y' {
    if !after_term(stream.look(-2)) {
      match substitution_like(stream, state) {
        Some(r) => return r
        None => ()
      }
    }
  }
  if ch == 't' {
    if !after_term(stream.look(-2)) {
      if stream.eat('r') is Some(_) {
        match substitution_like(stream, state) {
          Some(r) => return r
          None => ()
        }
      }
    }
  }
  if ch == '`' {
    return token_chain(stream, state, Some(ch), "variable-2")
  }
  if ch == '/' {
    if !stream.after_match_operator() {
      return Some("operator")
    } else {
      return token_chain(stream, state, Some(ch), "string-2", tail=true)
    }
  }
  if ch == '$' {
    let p = stream.pos
    if stream.skip(digit) ||
      (
        stream.eat('{') is Some(_) &&
        stream.skip(digit) &&
        stream.eat('}') is Some(_)
      ) {
      return Some("variable-2")
    } else {
      stream.pos = p
    }
  }
  if sigil(ch) {
    let p = stream.pos
    if (stream.eat('^') is Some(_) && stream.eat_if(upper) is Some(_)) ||
      (!sigil_amp(stream.look(-2)) && stream.eat_if(special_var) is Some(_)) {
      if stream.word_code() is Some(_) {
        return Some("variable-2")
      }
    }
    stream.pos = p
  }
  if sigil_amp(ch) {
    if stream.skip(var_word) ||
      (
        stream.eat('{') is Some(_) &&
        stream.skip(var_word) &&
        stream.eat('}') is Some(_)
      ) {
      if stream.word_code() is Some(_) {
        return Some("variable-2")
      } else {
        return Some("variable")
      }
    }
  }
  if ch == '#' {
    if stream.look(-2) != '$' {
      stream.pos = stream.string.length()
      return Some("comment")
    }
  }
  if op_char(ch) {
    let p = stream.pos
    // No operator in the Perl table exceeds three code units. A longer
    // run falls back to this single character. A host may have already
    // consumed a prefix of the enclosing token.
    if stream.start >= 0 && stream.start <= p {
      while stream.pos - stream.start <= 3 && stream.eat_if(op_char) is Some(_) {

      }
    } else {
      ignore(stream.skip(op_char))
    }
    if stream.word_code() is Some(_) {
      return Some("operator")
    } else {
      stream.pos = p
    }
  }
  if ch == '_' {
    if stream.pos == 1 {
      if stream.suffix(6) == "_END__" {
        return token_chain(stream, state, Some('\u{0}'), "comment")
      } else if stream.suffix(7) == "_DATA__" {
        return token_chain(stream, state, Some('\u{0}'), "variable-2")
      } else if stream.suffix(7) == "_C__" {
        return token_chain(stream, state, Some('\u{0}'), "string")
      }
    }
  }
  if word(ch) {
    let p = stream.pos
    if stream.look(-2) == '{' &&
      (stream.look(0) == '}' || (stream.skip(word) && stream.look(0) == '}')) {
      return Some("string")
    } else {
      stream.pos = p
    }
  }
  if upper(ch) {
    let l = stream.look(-2)
    let p = stream.pos
    ignore(stream.skip(upper_word))
    if digit_lower(stream.look(0)) {
      stream.pos = p
    } else {
      match stream.word_code() {
        None => return Some("meta")
        Some(c) => return Some(word_style(c, l))
      }
    }
  }
  if ident_start(ch) {
    let l = stream.look(-2)
    ignore(stream.skip(word))
    match stream.word_code() {
      None => return Some("meta")
      Some(c) => return Some(word_style(c, l))
    }
  }
  None
}

///|
pub fn State::new() -> State {
  { tokenize: Perl, }
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let cursor : Cursor = { string: line, start: 0, pos: 0, origin: 0, }
  @lexer.spans_from_code_units(line, pos => {
    cursor.start = pos
    cursor.pos = pos
    let style = run(self.tokenize, cursor, self)
    (cursor.pos, style)
  })
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line)).collect()
}
