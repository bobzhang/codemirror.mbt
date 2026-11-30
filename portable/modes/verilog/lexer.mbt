///|
priv struct Cursor {
  mut punc : String?
  mut word : String?
  line : String
  mut start : Int32
  mut pos : Int32
  origin : Int32
  indentation : () -> Int32
  column : () -> Int32
}

///|
fn index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn Cursor::current(s : Cursor) -> String {
  let start = index(s.line, s.start)
  s.line.unsafe_view(start~, end=index(s.line, s.pos).max(start)).to_owned()
}

///|
fn Cursor::sol(s : Cursor) -> Bool {
  s.pos == s.origin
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
fn Cursor::take(s : Cursor, f : (UInt16) -> Bool) -> Bool {
  guard s.pos >= 0 && s.pos < s.line.length() else { return false }
  let end = @lexer.take_while(s.line, s.pos, f)
  let got = end > s.pos
  s.pos = end
  got
}

///|
fn ident(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '$'
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('+'
  | '-'
  | '*'
  | '/'
  | '!'
  | '~'
  | '&'
  | '|'
  | '^'
  | '%'
  | '='
  | '?'
  | ':'
  | '<'
  | '>')
}

///|
fn dec(c : UInt16) -> Bool {
  digit(c) || c == '_'
}

///|
fn based(c : UInt16, radix : UInt16) -> Bool {
  match radix {
    'd' | 'D' => digit(c)
    'b' | 'B' => c is ('0' | '1' | 'x' | 'X' | 'z' | 'Z')
    'o' | 'O' => c is ('0'..<='7' | 'x' | 'X' | 'z' | 'Z')
    _ =>
      digit(c) || c is ('a'..<='f' | 'A'..<='F' | 'x' | 'X' | 'z' | 'Z' | '?')
  }
}

///|
fn number_end(line : String, i : Int32) -> Int32? {
  guard line.get(i) is Some(first) &&
    (digit(first) || first == '\'' || @tokenizer.is_space(first)) else {
    return None
  }
  let integer = if digit(first) {
    @lexer.take_while(line, i + 1, dec)
  } else {
    i
  }
  if integer > i {
    let dot = line.get(integer) == Some('.') &&
      line.get(integer + 1) is Some('0'..<='9')
    let fraction = if dot {
      @lexer.take_while(line, integer + 2, dec)
    } else {
      integer
    }
    if line.get(fraction) is Some('e' | 'E') {
      let exponent = fraction +
        (if line.get(fraction + 1) == Some('-') { 2 } else { 1 })
      if line.get(exponent) is Some(c) && dec(c) {
        return Some(@lexer.take_while(line, exponent + 1, dec))
      }
    }
    if dot {
      return Some(fraction)
    }
  }
  let width = if integer == i { i } else { @lexer.take_while(line, i, digit) }
  let quote = @tokenizer.whitespace_end(line, width)
  if line.get(quote) == Some('\'') {
    let kind = quote +
      (if line.get(quote + 1) is Some('s' | 'S') { 2 } else { 1 })
    if line.get(kind)
      is Some('d' | 'D' | 'b' | 'B' | 'o' | 'O' | 'h' | 'H' as radix) {
      let start = @tokenizer.whitespace_end(line, kind + 1)
      if line.get(start) is Some(c) && based(c, radix) {
        return Some(
          @lexer.take_while(line, start + 1, c => c == '_' || based(c, radix)),
        )
      }
    }
  }
  if integer > i {
    Some(integer)
  } else {
    None
  }
}

///|
fn closing_head(text : String) -> String? {
  if text.get(0) is Some(')' | '}' | ']') {
    return Some(text[:1].to_owned())
  }
  let i = if text.get(0) == Some('`') { 1 } else { 0 }
  let j = @lexer.take_while(text, i.min(text.length()), @lexer.ascii_word)
  if j > i {
    Some(text[:j].to_owned())
  } else {
    None
  }
}

///|
fn directive_word(s : String) -> String {
  if s.get(0) != Some('`') {
    return ""
  }
  s[1:@lexer.take_while(s, 1, @lexer.ascii_word)].to_owned()
}

///|
fn directive(s : String) -> Bool {
  directive_word(s)
  is ("ifdef"
  | "ifndef"
  | "elsif"
  | "else"
  | "endif"
  | "undef"
  | "undefineall"
  | "define"
  | "include"
  | "begin_keywords"
  | "celldefine"
  | "default"
  | "nettype"
  | "end_keywords"
  | "endcelldefine"
  | "line"
  | "nounconnected_drive"
  | "pragma"
  | "resetall"
  | "timescale"
  | "unconnected_drive")
}

///|
fn directive_begin(s : String) -> Bool {
  directive_word(s) is ("ifdef" | "ifndef" | "elsif" | "else")
}

///|
fn directive_end(s : String) -> Bool {
  directive_word(s) is ("elsif" | "else" | "endif")
}

///|
fn run(tok : Tok, s : Cursor, st : State) -> String? {
  let i = s.pos.clamp(min=0, max=s.line.length())
  match tok {
    Str => {
      let mut escaped = false
      for j in i..<s.line.length() {
        let c = s.line[j]
        if c == '"' && !escaped {
          st.tokenize = None
          s.pos = j + 1
          return Some("string")
        }
        escaped = !escaped && c == '\\'
      }
      if !escaped && !st.conf.multi_line_strings {
        st.tokenize = None
      }
      if s.pos < s.line.length() {
        s.pos = s.line.length()
      }
      Some("string")
    }
    Comment => {
      if s.line.unsafe_view(start=i, end=s.line.length()).find("*/") is Some(n) {
        st.tokenize = None
        s.pos = i + n + 2
      } else if s.pos < s.line.length() {
        s.pos = s.line.length()
      }
      Some("comment")
    }
  }
}

///|
fn token_base(s : Cursor, st : State) -> String? {
  let c = s.line.get(s.pos)
  match c {
    Some(',' | ';' | ':' | '.' | '[' | ']' | '{' | '}' | '(' | ')' as n) => {
      s.punc = Some(s.line.unsafe_view(start=s.pos, end=s.pos + 1).to_owned())
      s.pos += 1
      return if n is (',' | ';' | ':' | '.') { None } else { Some("bracket") }
    }
    Some('`') => {
      s.pos += 1
      guard s.take(ident) else { return None }
      let word = s.current()
      s.word = Some(word)
      if word.has_prefix("`uvm_") && word.has_suffix("_begin") {
        s.punc = Some("newblock")
      } else {
        ignore(s.eat_space())
        if s.line.get(s.pos) == Some('(') {
          s.punc = Some("newmacro")
        }
        s.pos -= s.current().length() - word.length()
      }
      return Some("def")
    }
    Some('$') => {
      s.pos += 1
      return if s.take(ident) { Some("meta") } else { None }
    }
    Some('#') => {
      s.pos += 1
      ignore(s.take(c => digit(c) || c is ('_' | '.')))
      return Some("def")
    }
    Some('@') => {
      s.pos += 1
      ignore(s.take(c => c == '@'))
      return Some("def")
    }
    Some('"') => {
      s.pos += 1
      st.tokenize = Some(Str)
      return run(Str, s, st)
    }
    Some('/') if s.line.get(s.pos + 1) == Some('*') => {
      s.pos += 2
      st.tokenize = Some(Comment)
      return run(Comment, s, st)
    }
    Some('/') if s.line.get(s.pos + 1) == Some('/') => {
      s.pos = s.line.length()
      return Some("comment")
    }
    _ => ()
  }
  let i = index(s.line, s.pos)
  if number_end(s.line, i) is Some(end) {
    s.pos += end - i
    return Some("number")
  }
  if s.take(operator) {
    s.punc = Some(s.current())
    return Some("meta")
  }
  if s.take(ident) {
    let word = s.current()
    guard keywords.contains(word) else { return Some("variable") }
    s.word = Some(word)
    if st.conf.open_close.contains(word) {
      s.punc = Some("newblock")
      if word == "fork" {
        ignore(s.eat_space())
        if s.line.get(s.pos) == Some(';') {
          s.punc = Some("newstatement")
        }
        s.pos -= s.current().length() - word.length()
      }
    }
    if statement_keywords.contains(word) {
      s.punc = Some("newstatement")
    }
    return Some("keyword")
  }
  if s.pos < s.line.length() {
    s.pos += 1
  }
  None
}
