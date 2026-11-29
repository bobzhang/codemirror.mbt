///|
fn token_comment(stream : Stream, st : State) -> (String?, String?) {
  let line = stream.line
  let from = stream.pos.max(0)
  if from < line.length() {
    match (stream.find_literal)("*/", from) {
      Some(i) => {
        stream.pos = i + 2
        st.tokenize = None
      }
      None => stream.pos = line.length()
    }
  }
  (Some("comment"), Some("comment"))
}

///|
fn token_string(
  stream : Stream,
  st : State,
  quote : UInt16,
) -> (String?, String?) {
  let line = stream.line
  let from = stream.pos.max(0).min(line.length())
  let delimiter = match quote {
    ')' => ")"
    '"' => "\""
    _ => "'"
  }
  // A failed or distant lookup can be shared by sibling style elements on
  // one physical line. Only backslashes immediately before a candidate affect it.
  fn escaped(end) {
    let mut i = end
    while i > from && line[i - 1] == '\\' {
      i -= 1
    }
    (end - i) % 2 == 1
  }
  for pos = from {
    match (stream.find_literal)(delimiter, pos) {
      Some(end) if escaped(end) => continue end + 1
      Some(end) => {
        stream.pos = if quote == ')' { end } else { end + 1 }
        st.tokenize = None
      }
      None => {
        stream.pos = stream.pos.max(line.length())
        if quote != ')' && !escaped(line.length()) {
          st.tokenize = None
        }
      }
    }
    break
  }
  (Some("string"), Some("string"))
}

///|
fn variable(stream : Stream) -> (String?, String?) {
  (
    Some("variable-2"),
    Some(
      if stream.line.get(stream.nonspace()) == Some(':') {
        "variable-definition"
      } else {
        "variable"
      },
    ),
  )
}

///|
fn token_hook(c : UInt16?, stream : Stream, st : State) -> (String?, String?)? {
  let line = stream.line
  match (st.conf.dialect, c) {
    (_, Some('/')) => {
      if stream.eat('*') {
        st.tokenize = Some(CComment)
        return Some(token_comment(stream, st))
      }
      if st.conf.dialect is (Scss | Less) {
        if stream.eat('/') {
          stream.pos = line.length()
          return Some((Some("comment"), Some("comment")))
        }
        return Some((Some("operator"), Some("operator")))
      }
      None
    }
    (Scss, Some(':')) if line.get(stream.nonspace()) == Some('{') =>
      Some((None, None))
    (Scss, Some('$')) => {
      let from = stream.origin()
      stream.pos += @lexer.take_while(line, from, ident_char) - from
      Some(variable(stream))
    }
    (Scss, Some('#')) | (Less, Some('@')) if stream.eat('{') =>
      Some((None, Some("interpolation")))
    (Less, Some('@')) if !less_at_rule(line, stream.origin()) => {
      stream.skip(word_char)
      Some(variable(stream))
    }
    (Less, Some('&')) => Some((Some("atom"), Some("atom")))
    _ => None
  }
}

///|
fn run_tokenizer(stream : Stream, st : State) -> (String?, String?) {
  let line = stream.line
  match st.tokenize {
    Some(Str(quote)) => return token_string(stream, st, quote)
    Some(CComment) => return token_comment(stream, st)
    Some(Parenthesized) => {
      ignore(stream.next())
      st.tokenize = if line.get(stream.nonspace()) is Some('"' | '\'' | ')') {
        None
      } else {
        Some(Str(')'))
      }
      return (None, Some("("))
    }
    None => ()
  }
  let c = stream.next()
  if token_hook(c, stream, st) is Some(result) {
    return result
  }
  let from = stream.origin()
  match c {
    Some('@') => {
      stream.skip(word_char)
      (Some("def"), Some(stream.current()))
    }
    Some('=') => (None, Some("compare"))
    Some('~' | '|') if stream.eat('=') => (None, Some("compare"))
    Some('"' | '\'' as q) => {
      st.tokenize = Some(Str(q))
      token_string(stream, st, q)
    }
    Some('#') => {
      stream.skip(word_char)
      (Some("atom"), Some("hash"))
    }
    Some('!') => {
      stream.pos += @lexer.take_while(
          line,
          stream.nonspace(),
          @lexer.ascii_word,
        ) -
        from
      (Some("keyword"), Some("important"))
    }
    Some('0'..<='9') => {
      stream.skip(unit_char)
      (Some("number"), Some("unit"))
    }
    Some('.') if line.get(stream.pos) is Some('0'..<='9') => {
      stream.skip(unit_char)
      (Some("number"), Some("unit"))
    }
    Some('-') => {
      if line.get(stream.pos) is Some('0'..<='9' | '.') {
        stream.skip(unit_char)
        return (Some("number"), Some("unit"))
      }
      if line.get(from) == Some('-') {
        stream.pos += @lexer.take_while(line, from + 1, word_char) - from
        stream.skip(word_char)
        return variable(stream)
      }
      let end = @lexer.take_while(line, from, @lexer.ascii_word)
      if end > from && line.get(end) == Some('-') {
        stream.pos += end - from + 1
        return (Some("meta"), Some("meta"))
      }
      // Upstream leaves the mode's previous token type set on a lone dash.
      (None, st.conf.ty)
    }
    Some(',' | '+' | '>' | '*' | '/') => (None, Some("select-op"))
    _ => {
      if c == Some('.') {
        let stem = if line.get(from) == Some('-') { from + 1 } else { from }
        if line.get(stem) is Some('_' | 'A'..<='Z' | 'a'..<='z') {
          stream.pos += @lexer.take_while(line, stem + 1, ident_char) - from
          return (Some("qualifier"), Some("qualifier"))
        }
      }
      if c is Some(':' | ';' | '{' | '}' | '[' | ']' | '(' | ')' as punct) {
        return (None, Some(punct.to_int().unsafe_to_char().to_string()))
      }
      let end = @lexer.take_while(line, from, u => ident_char(u) || u == '.')
      if end > from && line.get(end) == Some('(') {
        stream.pos += end - from
        if stream.current().to_lower()
          is ("url" | "url-prefix" | "domain" | "regexp") {
          st.tokenize = Some(Parenthesized)
        }
        return (Some("variable callee"), Some("variable"))
      }
      if (c is Some(u) && word_char(u)) || c is None {
        stream.skip(word_char)
        return (Some("property"), Some("word"))
      }
      (None, None)
    }
  }
}
