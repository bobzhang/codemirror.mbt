///|
/// Strict JSON (RFC 8259) as a `Mode[Bool]`, for `json`, `jsonl` and
/// `ndjson`.
///
/// Every line stands alone: a JSON string cannot span lines and there are
/// no comments, so an unterminated `"` or a stray `/*` colours its own line
/// only, never the records after it. Anything JSON does not allow is
/// `Invalid`: `//` and `/* */`, bare words such as `bad` or `trueish`, numbers
/// such as `01` or `1.`, unknown escapes and raw control characters in
/// strings. A string followed by `:` is a property. For JSON as JavaScript
/// reads it, with comments, see `mode(dialect=Json)`, registered as `jsonc`
/// and `json5`.
pub fn json() -> @syntax.Mode[Bool] {
  // The state says only whether this is the first line, where a byte order
  // mark may start the document.
  @syntax.Mode::new("json", initial=true, tokenize_line=(line, first, sink) => {
    json_line(line, first, sink)
    false
  })
  .with_folding([Brackets("{}[]")])
  .with_indent_rules(json_rules())
}

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
fn json_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\r' | '\n')
}

///|
/// The first character at or after `from` that is not JSON whitespace.
fn json_next(line : StringView, from : Int32) -> UInt16? {
  let mut i = from
  while i < line.length() && json_space(line[i]) {
    i += 1
  }
  line.get(i)
}

///|
fn json_line(line : StringView, first : Bool, sink : @syntax.TokenSink) -> Unit {
  let n = line.length()
  let mut at = 0
  while at < n {
    let c = line[at]
    match c {
      _ if json_space(c) => at += 1
      // A byte order mark may start the document, nowhere else.
      '\u{FEFF}' if first && at == 0 => at += 1
      '{' | '}' | '[' | ']' | ',' | ':' => {
        sink.push(at, at + 1, punctuation)
        at += 1
      }
      '"' => at = json_string(line, at, sink)
      '-' | '0'..<='9' => at = json_number(line, at, sink)
      // Not JSON numbers, but read as one run so all of it is invalid.
      '.' | '+' if line.get(at + 1) is Some('0'..<='9') =>
        at = json_number(line, at, sink)
      _ if is_ident_start(c) => {
        let end = ident_end(line, at)
        let tag = if line[at:end] is ("true" | "false" | "null") {
          atom
        } else {
          invalid
        }
        sink.push(at, end, tag)
        at = end
      }
      _ => {
        // One character, both halves of a surrogate pair together.
        let end = if c.is_leading_surrogate() && at + 1 < n {
          at + 2
        } else {
          at + 1
        }
        sink.push(at, end, invalid)
        at = end
      }
    }
  }
}

///|
/// The string whose quote is at `at`; returns where it ends. A key, a
/// string that `:` follows, is a property.
fn json_string(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  // Find the end first: whether this is a key decides the tag.
  let mut end = at + 1
  let mut closed = false
  while end < n {
    match line[end] {
      '"' => {
        end += 1
        closed = true
        break
      }
      '\\' => end = if end + 1 < n { end + 2 } else { end + 1 }
      _ => end += 1
    }
  }
  let body = if closed && json_next(line, end) == Some(':') {
    property
  } else {
    string
  }
  let mut from = at
  let mut i = at + 1
  let stop = if closed { end - 1 } else { end }
  while i < stop {
    let c = line[i]
    if c == '\\' {
      let len = escape_length(line, i)
      if i > from {
        sink.push(from, i, body)
      }
      if len > 0 {
        sink.push(i, i + len, escape)
        i += len
      } else {
        // An unknown escape: the backslash and the character after it,
        // both halves of a surrogate pair together.
        let bad = if i + 1 >= stop {
          i + 1
        } else if line[i + 1].is_leading_surrogate() && i + 2 < stop {
          i + 3
        } else {
          i + 2
        }
        sink.push(i, bad, invalid)
        i = bad
      }
      from = i
    } else if c < 0x20 {
      if i > from {
        sink.push(from, i, body)
      }
      sink.push(i, i + 1, invalid)
      i += 1
      from = i
    } else {
      i += 1
    }
  }
  if end > from {
    sink.push(from, end, body)
  }
  end
}

///|
/// The length of the valid escape at `at`, or 0.
fn escape_length(line : StringView, at : Int32) -> Int32 {
  match line.get(at + 1) {
    Some('"' | '\\' | '/' | 'b' | 'f' | 'n' | 'r' | 't') => 2
    Some('u') => {
      for k in 2..<6 {
        guard line.get(at + k) is Some(h) &&
          h is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') else {
          return 0
        }
      }
      6
    }
    _ => 0
  }
}

///|
/// The number, or what looks like one, at `at`; returns where it ends.
fn json_number(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  let n = line.length()
  // The whole run of characters a number could be made of.
  let mut end = at
  while end < n &&
        (
          line[end] is ('0'..<='9' | '.' | '+' | '-' | 'e' | 'E') ||
          is_ident_char(line[end])
        ) {
    end += 1
  }
  let valid = lexmatch line[at:end] with longest {
    (
      re"^-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+\-]?[0-9]+)?" as s,
      after=rest,
    ) => s.length() > 0 && rest.length() == 0
    _ => false
  }
  sink.push(at, end, if valid { number } else { invalid })
  end
}
