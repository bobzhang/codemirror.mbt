///|
priv struct Cursor {
  line : String
  mut pos : Int32
  mut start : Int32
  mut trailing_slashes_end : Int32
  text_stop : UInt16?
  column : () -> Int32
}

///|
fn slice_index(line : String, index : Int32) -> Int32 {
  if index < 0 {
    (line.length() + index).max(0)
  } else {
    index.min(line.length())
  }
}

///|
fn Cursor::current(self : Cursor) -> String {
  let from = slice_index(self.line, self.start)
  let end = slice_index(self.line, self.pos)
  self.line.unsafe_view(start=from.min(end), end~).to_owned()
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  let c = self.line.get(self.pos)
  if self.pos < self.line.length() {
    self.pos += 1
  }
  c
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::take(self : Cursor, accepts : (UInt16) -> Bool) -> Bool {
  guard self.pos >= 0 && self.pos < self.line.length() else { return false }
  let from = self.pos
  self.pos = @lexer.take_while(self.line, from, accepts)
  self.pos > from
}

///|
fn Cursor::literal(
  self : Cursor,
  text : String,
  ignore_case~ : Bool = false,
) -> Bool {
  let from = slice_index(self.line, self.pos)
  let to = slice_index(self.line, self.pos + text.length())
  guard to - from == text.length() else { return false }
  // All mode delimiters are ASCII. DOCTYPE contains no letter with a
  // non-ASCII lowercase equivalent, so a bounded code-unit comparison suffices.
  for i in 0..<text.length() {
    let c = self.line[from + i]
    if c != text[i] &&
      !(ignore_case && c is ('a'..<='z') && c.to_int() - 32 == text[i].to_int()) {
      return false
    }
  }
  self.pos += text.length()
  true
}

///|
fn name_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('.' | '-')
}

///|
fn tag_word_unit(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) && !(c is ('=' | '<' | '>' | '"' | '\''))
}

///|
/// Derive the bulk-search delimiters from the same predicate as short words.
let word_delimiters : Array[UInt16] = {
  let out = []
  for code in 0..<0x10000 {
    let c = code.to_uint16()
    if !tag_word_unit(c) {
      out.push(c)
    }
  }
  out
}

///|
fn tag_word_stop(line : String, from : Int32) -> Int32 {
  let length = line.length()
  let first = from + (length - from).min(64)
  for i in from..<first {
    if !tag_word_unit(line[i]) {
      return i
    }
  }
  // On long values use the library's bounded UTF-16 search. Growing the
  // window keeps work proportional to this word, including among short words.
  for pos = first, size = 128; pos < length; {
    let limit = pos + (length - pos).min(size)
    let mut stop = limit
    for c in word_delimiters {
      if stop == pos {
        break
      }
      if line.unsafe_view(start=pos, end=stop).find_code_unit(c) is Some(i) {
        stop = pos + i
      }
    }
    if stop < limit {
      return stop
    }
    continue limit, (size * 2).min(32768)
  } nobreak {
    length
  }
}

///|
fn run_tokenizer(input : Cursor, st : State) -> String? {
  match st.tokenize {
    InText => in_text(input, st)
    InTag => in_tag(input, st)
    InAttribute(quote) => in_attribute(input, st, quote)
    Doctype(depth) => doctype(input, st, depth)
    InBlock(style, term) => in_block(input, st, style, term)
  }
}

///|
fn in_text(input : Cursor, st : State) -> String? {
  match input.next() {
    Some('<') => {
      if input.eat('!') {
        if input.eat('[') {
          if input.literal("CDATA[") {
            return in_block(input, st, "atom", "]]>")
          }
        } else if input.literal("--") {
          return in_block(input, st, "comment", "-->")
        } else if input.literal("DOCTYPE", ignore_case=true) {
          ignore(input.take(name_unit))
          return doctype(input, st, 1)
        }
        return None
      }
      if input.eat('?') {
        ignore(input.take(name_unit))
        st.tokenize = InBlock("meta", "?>")
        return Some("meta")
      }
      st.conf.ty = Some(if input.eat('/') { "closeTag" } else { "openTag" })
      st.tokenize = InTag
      Some("tag bracket")
    }
    Some('&') => {
      let ok = if input.eat('#') {
        if input.eat('x') {
          input.take(c => c is ('a'..<='f' | 'A'..<='F' | '0'..<='9'))
        } else {
          input.take(c => c is ('0'..<='9'))
        }
      } else {
        input.take(c => name_unit(c) || c == ':')
      }
      Some(if ok && input.eat(';') { "atom" } else { "error" })
    }
    _ => {
      match input.text_stop {
        None => ignore(input.take(c => !(c is ('<' | '&'))))
        Some(stop) => ignore(input.take(c => !(c is ('<' | '&')) && c != stop))
      }
      None
    }
  }
}

///|
fn in_tag(input : Cursor, st : State) -> String? {
  match input.next() {
    Some('>') => {
      st.tokenize = InText
      st.conf.ty = Some("endTag")
      Some("tag bracket")
    }
    Some('/') if input.eat('>') => {
      st.tokenize = InText
      st.conf.ty = Some("selfcloseTag")
      Some("tag bracket")
    }
    Some('=') => {
      st.conf.ty = Some("equals")
      None
    }
    Some('<') => {
      st.tokenize = InText
      st.state = Base
      st.tag_name = None
      st.tag_start = None
      match in_text(input, st) {
        Some(t) => Some(t + " tag error")
        None => Some("tag error")
      }
    }
    Some('"' | '\'' as quote) => {
      st.string_start_col = (input.column)()
      in_attribute(input, st, quote)
    }
    _ => {
      // The greedy word rule ends at the last non-slash in the run.
      let from = slice_index(input.line, input.pos)
      // A line cursor advances monotonically and can reuse a trailing slash run.
      if from < input.trailing_slashes_end {
        return Some("word")
      }
      // A slash-only word emits one code unit per editor callback. Stop as
      // soon as the slash run reaches its delimiter, without scanning it a
      // second time to trim the word.
      let mut first = from
      while first < input.line.length() && input.line[first] == '/' {
        first += 1
      }
      if first > from &&
        (first == input.line.length() || !tag_word_unit(input.line[first])) {
        input.trailing_slashes_end = first
        return Some("word")
      }
      let stop = tag_word_stop(input.line, first)
      input.trailing_slashes_end = stop
      let mut end = stop
      while end > from && input.line[end - 1] == '/' {
        end -= 1
      }
      input.pos += end - from
      Some("word")
    }
  }
}

///|
fn in_attribute(input : Cursor, st : State, quote : UInt16) -> String? {
  let from = input.pos.max(0).min(input.line.length())
  for i in from..<input.line.length() {
    if input.line[i] == quote {
      input.pos = i + 1
      st.tokenize = InTag
      return Some("string")
    }
  }
  input.pos = input.pos.max(input.line.length())
  st.tokenize = InAttribute(quote)
  Some("string")
}

///|
fn in_block(
  input : Cursor,
  st : State,
  style : String,
  term : String,
) -> String? {
  while input.pos < 0 {
    if input.literal(term) {
      st.tokenize = InText
      return Some(style)
    }
    input.pos += 1
  }
  let end = input.line.length()
  if input.pos < end &&
    input.line.unsafe_view(start=input.pos, end~).find(term[:]) is Some(i) {
    input.pos += i + term.length()
    st.tokenize = InText
  } else {
    input.pos = input.pos.max(end)
    st.tokenize = InBlock(style, term)
  }
  Some(style)
}

///|
fn doctype(input : Cursor, st : State, initial_depth : Int32) -> String? {
  let mut depth = initial_depth
  for i in input.pos.max(0)..<input.line.length() {
    match input.line[i] {
      '<' => depth += 1
      '>' => {
        depth -= 1
        if depth == 0 {
          input.pos = i + 1
          st.tokenize = InText
          return Some("meta")
        }
      }
      _ => ()
    }
  }
  input.pos = input.pos.max(input.line.length())
  st.tokenize = Doctype(depth)
  Some("meta")
}
