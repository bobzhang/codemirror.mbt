///|
fn tokenizer(s : Cursor, state : State) -> String? {
  if state.in_string {
    state.in_string = !s.quote('"')
    return r(state, s, "string")
  }
  if state.in_atom {
    state.in_atom = !s.quote('\'')
    return r(state, s, "atom")
  }
  if s.run(@tokenizer.is_space) {
    return r(state, s, "whitespace")
  }
  if state.token_stack.is_empty() && s.attribute() {
    return r(
      state,
      s,
      if type_words.contains(s.current()) {
        "type"
      } else {
        "attribute"
      },
    )
  }
  let ch = s.next()
  match ch {
    Some('%') => {
      s.pos = s.line.length()
      return r(state, s, "comment")
    }
    Some(':') => return r(state, s, "colon")
    Some('?' | '#') => {
      ignore(s.run(@tokenizer.is_space))
      ignore(s.run(c => name_char(c) || c == '@'))
      return r(state, s, if ch == Some('?') { "macro" } else { "record" })
    }
    Some('$') => {
      if s.next() == Some('\\') {
        let start = index_at(s.line, s.pos)
        let end = escape_end(s.line, start)
        if end == start {
          return r(state, s, "error")
        }
        s.pos += end - start
      }
      return r(state, s, "number")
    }
    Some('.') => return r(state, s, "dot")
    Some('\'') => {
      state.in_atom = !s.quote('\'')
      if !state.in_atom {
        let tail = @tokenizer.whitespace_end(s.line, index_at(s.line, s.pos))
        if s.arity(tail) {
          return r(state, s, "fun")
        }
        if s.line.get(tail) is Some('(' | ':') {
          return r(state, s, "function")
        }
      }
      return r(state, s, "atom")
    }
    Some('"') => {
      state.in_string = !s.quote('"')
      return r(state, s, "string")
    }
    Some(c) if upper(c) => {
      ignore(s.run(u => name_char(u) || u == '@'))
      return r(state, s, "variable")
    }
    Some(c) if lower(c) => {
      ignore(s.run(u => name_char(u) || u == '@'))
      let tail = @tokenizer.whitespace_end(s.line, index_at(s.line, s.pos))
      if s.arity(tail) {
        return r(state, s, "fun")
      }
      let w = s.current()
      let kind = if keyword_words.contains(w) {
        "keyword"
      } else if operator_atom_words.contains(w) {
        "operator"
      } else if s.line.get(tail) == Some('(') {
        if bif_words.contains(w) &&
          (
            peek_token_str(state, 1) != Some(":") ||
            peek_token_str(state, 2) == Some("erlang")
          ) {
          "builtin"
        } else if guard_words.contains(w) {
          "guard"
        } else {
          "function"
        }
      } else if s.line.get(tail) == Some(':') {
        if w == "erlang" {
          "builtin"
        } else {
          "function"
        }
      } else if w == "true" || w == "false" {
        "boolean"
      } else {
        "atom"
      }
      return r(state, s, kind)
    }
    Some(c) if digit(c) => {
      ignore(s.run(digit))
      if s.line.get(s.pos) == Some('#') {
        s.pos += 1
        if !s.run(radix) {
          s.pos -= 1
        }
      } else if s.line.get(s.pos) == Some('.') &&
        s.line.get(s.pos + 1) is Some(d) &&
        digit(d) {
        s.pos += 1
        ignore(s.run(digit))
        if s.line.get(s.pos) is Some('e' | 'E') {
          let before = s.pos
          s.pos += 1
          if s.line.get(s.pos) is Some('-' | '+') {
            s.pos += 1
          }
          if !s.run(digit) {
            s.pos = before
          }
        }
      }
      return r(state, s, "number")
    }
    _ => ()
  }
  if s.punct(open_paren_words, "<([{", false) {
    return r(state, s, "open_paren")
  }
  if s.punct(close_paren_words, ">)]}", false) {
    return r(state, s, "close_paren")
  }
  if s.punct(separator_words, "->,;", true) {
    return r(state, s, "separator")
  }
  if s.punct(operator_symbol_words, "+-*/<>=|:!", true) {
    return r(state, s, "operator")
  }
  rval(state, s, None)
}
