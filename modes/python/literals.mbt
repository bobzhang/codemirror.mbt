///|
priv enum NumberRule {
  FloatFraction
  FloatPoint
  FloatLeadingDot
  Hex
  Binary
  Octal
  Decimal
}

///|
fn Stream::match_number(self : Stream, rule : NumberRule) -> Bool {
  let pos = self.suffix_start()
  guard self.line.get(pos) is Some('0'..<='9' | '.' | '_') else { return false }
  let tail = self.line[pos:]
  let n = match rule {
    FloatFraction =>
      lexmatch tail with longest {
        (re"^[0-9_]*[.][0-9]+([eE][+\-]?[0-9]+)?" as number, after=_) =>
          number.length()
        _ => 0
      }
    FloatPoint =>
      lexmatch tail with longest {
        (re"^[0-9_]+[.][0-9]*" as number, after=_) => number.length()
        _ => 0
      }
    FloatLeadingDot =>
      lexmatch tail with longest {
        (re"^[.][0-9]+" as number, after=_) => number.length()
        _ => 0
      }
    Hex =>
      lexmatch tail with longest {
        (re"^0[xX][0-9a-fA-F_]+" as number, after=_) => number.length()
        _ => 0
      }
    Binary =>
      lexmatch tail with longest {
        (re"^0[bB][01_]+" as number, after=_) => number.length()
        _ => 0
      }
    Octal =>
      lexmatch tail with longest {
        (re"^0[oO][0-7_]+" as number, after=_) => number.length()
        _ => 0
      }
    Decimal =>
      lexmatch tail with longest {
        (re"^[1-9][0-9_]*(e[+\-]?[0-9_]+)?" as number, after=_) =>
          number.length()
        _ => 0
      }
  }
  self.pos += n
  n > 0
}

///|
fn Stream::number(self : Stream) -> Bool {
  guard self.line.get(self.suffix_start()) is Some('0'..<='9' | '.') else {
    return false
  }
  // Each alternative is tried at the cursor left by the preceding match.
  let fraction = self.match_number(FloatFraction)
  let point = self.match_number(FloatPoint)
  let leading_dot = self.match_number(FloatLeadingDot)
  if fraction || point || leading_dot {
    if self.line.get(self.pos) is Some('j' | 'J') {
      self.pos += 1
    }
    return true
  }
  let hex = self.match_number(Hex)
  let binary = self.match_number(Binary)
  let octal = self.match_number(Octal)
  let decimal = self.match_number(Decimal)
  if decimal && self.line.get(self.pos) is Some('j' | 'J') {
    self.pos += 1
  }
  let pos = self.suffix_start()
  let zero = self.line.get(pos) == Some('0') &&
    !(self.line.get(pos + 1) is Some('0'..<='9' | 'x' | 'X'))
  if zero {
    self.pos += 1
  }
  if hex || binary || octal || decimal || zero {
    if self.line.get(self.pos) is Some('l' | 'L') {
      self.pos += 1
    }
    return true
  }
  false
}

///|
fn prefix_unit(c : UInt16) -> UInt16 {
  if c is ('A'..<='Z') {
    (c.to_int() + 32).to_uint16()
  } else {
    c
  }
}

///|
fn Stream::open_string(self : Stream, py3 : Bool) -> Bool {
  let line = self.line
  let pos = self.suffix_start()
  guard line.get(pos) is Some(first) else { return false }
  let mut i = pos
  if !(first is ('"' | '\'')) {
    let a = prefix_unit(first)
    guard a is ('r' | 'u' | 'b' | 'f') else { return false }
    i += 1
    if line.get(i) is Some(c) && !(c is ('"' | '\'')) {
      let b = prefix_unit(c)
      let two = (a == 'b' && b == 'r') ||
        (if py3 {
          (a == 'r' && b is ('b' | 'f')) || (a == 'f' && b == 'r')
        } else {
          a == 'u' && b == 'r'
        })
      guard two else { return false }
      i += 1
    }
  }
  guard line.get(i) is Some('"' | '\'' as quote) else { return false }
  let quotes = if line.get(i + 1) == Some(quote) &&
    line.get(i + 2) == Some(quote) {
    3
  } else {
    1
  }
  self.pos += i - pos + quotes
  true
}

///|
fn string_factory(cur : String, outer : Tok) -> Tok {
  let start = @lexer.take_while(cur, 0, c => {
    prefix_unit(c) is ('r' | 'u' | 'b' | 'f')
  })
  // Only ASCII prefix units were removed. Keep an embedded editor's exact raw
  // token text even when its supplied start bisects a surrogate pair.
  let delimiter = cur.unsafe_substring(start~, end=cur.length())
  let single = delimiter.length() == 1
  if cur.contains_code_unit('f') || cur.contains_code_unit('F') {
    FmtStr(delimiter, single, outer)
  } else {
    Str(delimiter, single, outer)
  }
}

///|
fn token_string(
  delimiter : String,
  single : Bool,
  outer : Tok,
  stream : Stream,
  st : State,
  fmt : Bool,
) -> String? {
  while !stream.eol() {
    // eatWhile reads physical units; match uses the signed suffix origin.
    if stream.pos >= 0 {
      stream.pos = @lexer.take_while(stream.line, stream.pos, c => {
        !(c is ('"' | '\'' | '\\')) && !(fmt && c is ('{' | '}'))
      })
    }
    if stream.eat('\\') {
      // The escape covers one code unit. Any trailing surrogate is ordinary
      // string content, so both backends make the same continuation decision.
      if !stream.eol() {
        stream.pos += 1
      }
      if single && stream.eol() {
        return Some("string")
      }
    } else if stream.match_str(delimiter) {
      st.tokenize = outer
      return Some("string")
    } else if fmt && stream.match_str("{{") {
      return Some("string")
    } else if fmt && stream.match_str("{", consume=false) {
      st.tokenize = Nested(0, st.tokenize)
      if stream.current() != "" {
        return Some("string")
      }
      return run_tokenizer(stream, st)
    } else if fmt && stream.match_str("}}") {
      return Some("string")
    } else if fmt && stream.match_str("}") {
      return Some("error")
    } else if !stream.eol() {
      stream.advance()
    }
  }
  if single {
    if st.conf.single_line_string_errors {
      return Some("error")
    }
    st.tokenize = outer
  }
  Some("string")
}
