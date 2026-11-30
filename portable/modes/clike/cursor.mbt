///|
pub(all) enum HookCall {
  Character(String)
  After(String?)
  Resume
}

///|
priv struct Cursor {
  // A raw editor can finish a zero-width numeric match in its token hook.
  min_number_length : Int32
  whitespace_start : (Int32) -> Int32
  physical : StringView
  line : String
  mut start : Int32
  mut pos : Int32
  line_start : Int32
  slice : (Int32, Int32) -> String
  indentation : () -> Int32
  column : () -> Int32
  hook : ((Cursor, HookCall) -> String??)?
}

///|
fn Cursor::dispatch(s : Cursor, call : HookCall) -> String?? {
  match s.hook {
    Some(f) => f(s, call)
    None => None
  }
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn Cursor::current(s : Cursor) -> String {
  (s.slice)(s.start, s.pos)
}

///|
// A suffix of current() uses the stream's own slice implementation, including
// raw editor code units if a caller has moved start separately from pos.
fn Cursor::current_from(s : Cursor, skip : Int32) -> String {
  let token = @lexer.token_view(s.physical, s.start, s.pos)
  guard skip < token.length() else { return "" }
  let start = token.start_offset() - s.physical.start_offset()
  (s.slice)(start + skip, s.pos)
}

///|
fn Cursor::sol(s : Cursor) -> Bool {
  s.pos == s.line_start
}

///|
fn Cursor::eol(s : Cursor) -> Bool {
  s.pos >= s.line.length()
}

///|
let ascii_text : Array[String] = Array::makei(128, i => {
  i.to_char().unwrap().to_string()
})

///|
fn Cursor::peek(s : Cursor) -> String? {
  if s.pos < 0 {
    Some("")
  } else if s.eol() {
    None
  } else if s.line[s.pos] < 128 {
    Some(ascii_text[s.line[s.pos].to_int()])
  } else {
    Some((s.slice)(s.pos, s.pos + 1))
  }
}

///|
fn Cursor::next(s : Cursor) -> String? {
  let c = s.peek()
  if c is Some(_) {
    s.pos += 1
  }
  c
}

///|
fn Cursor::eat(s : Cursor, c : String) -> String? {
  guard c.length() == 1 && s.line.get(s.pos) == Some(c[0]) else { return None }
  s.pos += 1
  Some(c)
}

///|
fn Cursor::eat_if(s : Cursor, rule : UnitRule) -> String? {
  if s.pos >= 0 && s.pos < s.line.length() && rule(s.line, s.pos) {
    s.next()
  } else {
    None
  }
}

///|
fn Cursor::eat_while(s : Cursor, rule : UnitRule) -> Bool {
  let before = s.pos
  while s.pos >= 0 && s.pos < s.line.length() && rule(s.line, s.pos) {
    s.pos += 1
  }
  s.pos > before
}

///|
fn Cursor::eat_space(s : Cursor) -> Bool {
  let before = s.pos
  if before >= 0 && before < s.line.length() {
    s.pos = @tokenizer.whitespace_end(s.line, before)
  }
  s.pos > before
}

///|
fn Cursor::match_str(s : Cursor, text : String, consume~ : Bool = true) -> Bool {
  let from = slice_index(s.line, s.pos)
  if (
      s.pos < 0 &&
      slice_index(s.line, s.pos + text.length()) - from != text.length()
    ) ||
    !starts(s.line, from, text) {
    return false
  }
  if consume {
    s.pos += text.length()
  }
  true
}

///|
fn Cursor::match_length(
  s : Cursor,
  rule : Matcher,
  consume~ : Bool = true,
) -> Int32? {
  let length = rule(s.line, slice_index(s.line, s.pos))
  if consume && length is Some(n) {
    s.pos += n
  }
  length
}

///|
fn Cursor::matches(s : Cursor, rule : Matcher, consume~ : Bool = true) -> Bool {
  s.match_length(rule, consume~) is Some(_)
}

///|
fn Cursor::back_up(s : Cursor, n : Int32) -> Unit {
  s.pos -= n
}

///|
fn Cursor::skip_to_end(s : Cursor) -> Unit {
  s.pos = s.line.length()
}

///|
fn Cursor::skip_to(s : Cursor, text : String) -> Bool {
  let start = s.pos.max(0).min(s.line.length())
  guard text.length() == 1 else { return false }
  for i in start..<s.line.length() {
    if s.line[i] == text[0] {
      s.pos = i
      return true
    }
  }
  false
}

///|
fn Cursor::raw_delimiter(s : Cursor) -> String? {
  let i = slice_index(s.line, s.pos)
  if s.line.get(i) != Some('"') {
    return None
  }
  for j = i + 1; j < s.line.length() && j - i <= 17; j = j + 1 {
    let c = s.line[j]
    if c == '(' {
      s.pos += j + 1 - i
      return Some((s.slice)(i + 1, j))
    }
    if c is ('\\' | ')') || @tokenizer.is_space(c) {
      break
    }
  }
  None
}

///|
fn first_text(line : String) -> String {
  if line.is_empty() || line[0].is_leading_surrogate() {
    ""
  } else {
    line[0:1].to_owned()
  }
}
