///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn hex(c : UInt16) -> Bool {
  digit(c) || c is ('a'..<='f' | 'A'..<='F')
}

///|
fn operator_char(c : UInt16) -> Bool {
  "+-*/^<>=!&|~$:".contains_code_unit(c)
}

///|
fn exponent(line : String, pos : Int32, require_sign : Bool) -> Int32 {
  if line.get(pos) != Some('e') {
    return pos
  }
  let digits = match line.get(pos + 1) {
    Some('+' | '-') => pos + 2
    _ if require_sign => return pos
    _ => pos + 1
  }
  if line.get(digits) is Some(c) && digit(c) {
    @lexer.take_while(line, digits + 1, digit)
  } else {
    pos
  }
}

///|
fn follows_if(line : String, pos : Int32) -> Bool {
  let p = @tokenizer.whitespace_end(line, pos)
  if line.get(p) != Some('i') || line.get(p + 1) != Some('f') {
    return false
  }
  match line.get(p + 2) {
    None => true
    Some(c) => @tokenizer.is_space(c)
  }
}

///|
fn word_at(line : String, start : Int32, end : Int32) -> String {
  let from = if start < 0 { (line.length() + start).max(0) } else { start }
  if end <= from || end - from > "NA_character_".length() {
    return ""
  }
  for i in from..<end {
    if line[i] > 127 {
      return ""
    }
  }
  line[from:end].to_owned()
}

///|
fn find_delimiter(line : String, start : Int32, needle : StringView) -> Int32? {
  let tail = line.clamped_view(start~)
  tail.find(needle).map(i => tail.start_offset() + i)
}

///|
fn State::base(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  self.cur_punc.val = None
  let len = line.length()
  guard line.get(pos) is Some(ch) else {
    return (if pos < 0 { pos + 1 } else { pos }, None)
  }
  let next = pos + 1
  match ch {
    '#' => (len, Some("comment"))
    '0' if line.get(next) == Some('x') =>
      (@lexer.take_while(line, next + 1, hex), Some("number"))
    '.' if line.get(next) is Some(c) && digit(c) =>
      (
        exponent(line, @lexer.take_while(line, next + 1, digit), false),
        Some("number"),
      )
    '0'..<='9' => {
      let mut end = @lexer.take_while(line, next, digit)
      if line.get(end) == Some('.') && line.get(end + 1) is Some(c) && digit(c) {
        end = @lexer.take_while(line, end + 2, digit)
      }
      end = exponent(line, end, true)
      (if line.get(end) == Some('L') { end + 1 } else { end }, Some("number"))
    }
    '\'' | '"' => {
      self.string_quote = Some(ch)
      (next, Some("string"))
    }
    '`' => {
      let close = find_delimiter(line, next, "`")
      (
        if close is Some(i) && i > next {
          i + 1
        } else {
          next
        },
        Some("variable-3"),
      )
    }
    '.' if line.get(next) is Some(c) &&
      !(c is ('\n' | '\r' | '\u{2028}' | '\u{2029}')) &&
      line.get(next + 1) is Some(v) &&
      (v == '.' || digit(v)) =>
      (
        if v == '.' {
          next + 2
        } else {
          @lexer.take_while(line, next + 2, digit)
        },
        Some("keyword"),
      )
    'A'..<='Z' | 'a'..<='z' | '.' => {
      let end = @lexer.take_while(line, next, c => {
        @lexer.ascii_word(c) || c == '.'
      })
      let word = word_at(line, start, end)
      if common_atoms.contains(word) {
        return (end, Some("atom"))
      }
      if common_keywords.contains(word) {
        if common_block_keywords.contains(word) && !follows_if(line, end) {
          self.cur_punc.val = Some("block")
        }
        return (end, Some("keyword"))
      }
      (
        end,
        Some(
          if common_builtins.contains(word) {
            "builtin"
          } else {
            "variable"
          },
        ),
      )
    }
    '%' => {
      let close = find_delimiter(line, next, "%")
      (if close is Some(i) { i + 1 } else { next }, Some("operator variable-2"))
    }
    '<' if line.get(next) == Some('-') => (next + 1, Some("operator arrow"))
    '<' if line.get(next) == Some('<') && line.get(next + 1) == Some('-') =>
      (next + 2, Some("operator arrow"))
    '-' if line.get(next) == Some('>') =>
      (
        if line.get(next + 1) == Some('>') {
          next + 2
        } else {
          next + 1
        },
        Some("operator arrow"),
      )
    '=' if self.ctx.arg_list => (next, Some("arg-is"))
    '$' => (next, Some("operator dollar"))
    _ if operator_char(ch) =>
      (@lexer.take_while(line, next, operator_char), Some("operator"))
    '(' | ')' | '{' | '}' | '[' | ']' | ';' => {
      self.cur_punc.val = Some(line[pos:next].to_owned())
      (next, if ch == ';' { Some("semi") } else { None })
    }
    _ => (next, None)
  }
}

///|
fn State::string_token(
  self : State,
  quote : UInt16,
  line : String,
  pos : Int32,
  failed_brace : Ref[Bool]?,
) -> (Int32, String?) {
  if line.get(pos) != Some('\\') {
    let mut end = pos.max(0)
    while end < line.length() {
      if line[end] == quote {
        self.string_quote = None
        end += 1
        break
      }
      if line[end] == '\\' {
        break
      }
      end += 1
    }
    return (end, Some("string"))
  }
  let ch = line.get(pos + 1)
  let mut end = (pos + 2).min(line.length())
  if ch is Some('u' | 'U') && line.get(end) == Some('{') {
    end += 1
    if !(failed_brace is Some(cache) && cache.val) {
      if find_delimiter(line, end, "}") is Some(close) {
        return (close + 1, Some("string-2"))
      }
      if failed_brace is Some(cache) {
        cache.val = true
      }
    }
  }
  let digits = match ch {
    Some('x') => 2
    Some('u') => 4
    Some('U') => 8
    _ => 0
  }
  if digits > 0 && digits <= line.length() - end {
    for i in 0..<digits {
      if !hex(line[end + i]) {
        return (end, Some("string-2"))
      }
    }
    end += digits
  }
  if ch is Some('0'..<='7') {
    for _ in 0..<2 {
      if line.get(end) is Some('0'..<='7') {
        end += 1
      } else {
        break
      }
    }
  }
  (end, Some("string-2"))
}
