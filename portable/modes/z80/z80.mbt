// Z80 and eZ80 assembly highlighting follows CodeMirror 5.

///|
priv enum Context {
  Initial
  Operand
  Condition
  AfterRegister
}

///|
pub struct State {
  priv ez80 : Bool
  priv mut context : Context
}

///|
fn opcode(word : StringView, ez80 : Bool) -> Context? {
  lexmatch word {
    re"^(exx?|(ld|cp)([di]r?)?|pop|push|ad[cd]|cpl|daa|dec|inc|neg|sbc|sub|and|bit|[cs]cf|x?or|res|set|r[lr]c?a?|r[lr]d|s[lr]a|srl|djnz|nop|[de]i|halt|im)$" =>
      return Some(Operand)
    re"^(call|j[pr]|ret[in]?)$" => return Some(Condition)
    _ => ()
  }
  if ez80 {
    lexmatch word {
      re"^([lp]ea|in([di]mr?|ir?|irx|2r?)|ot(dmr?|[id]rx|imr?)|out(0?|[di]r?|[di]2r?)|tst(io)?|slp)$" =>
        Some(Operand)
      re"^(rst|(rs|st)mix)$" => Some(Condition)
      _ => None
    }
  } else {
    lexmatch word {
      re"^(in([di]r?)?|rst|ot[di]r|out[di]?)$" => Some(Operand)
      re"^(b_?(call|jump))$" => Some(Condition)
      _ => None
    }
  }
}

///|
fn State::word_style(self : State, raw : String) -> String? {
  // Each upstream pattern is anchored and ends at an ASCII word boundary.
  // An eZ80 suffix (also an unrecognized one) does not change the opcode
  // match before its dot. Embedded modes can supply a longer current() slice.
  let end = @lexer.take_while(raw, 0, @lexer.ascii_word)
  guard end > 0 else { return None }
  let word = raw[:end].to_lower()
  match self.context {
    Operand | AfterRegister =>
      match word {
        "a"
        | "af"
        | "b"
        | "bc"
        | "c"
        | "d"
        | "de"
        | "e"
        | "h"
        | "hl"
        | "l"
        | "i"
        | "ix"
        | "iy"
        | "r"
        | "sp" => {
          self.context = AfterRegister
          return Some("var2")
        }
        _ => ()
      }
    Condition =>
      match word {
        "z" | "nz" | "c" | "nc" | "p" | "po" | "pe" | "m" => {
          self.context = AfterRegister
          return Some("var3")
        }
        _ => ()
      }
    Initial => ()
  }
  if opcode(word, self.ez80) is Some(context) {
    self.context = context
    return Some("keyword")
  }
  if self.context is AfterRegister {
    lexmatch word {
      re"^([0-9a-f]+h|[0-7]+o|[01]+b|[0-9]+d?)$" => return Some("number")
      _ => ()
    }
  }
  match word {
    "hx"
    | "hy"
    | "lx"
    | "ly"
    | "ixh"
    | "ixl"
    | "iyh"
    | "iyl"
    | "slia"
    | "sll" => Some("error")
    _ => None
  }
}

///|
fn char_literal_end(line : String, start : Int32) -> Int32 {
  // In the upstream /\\?.'/ pattern the dot consumes one UTF-16 code unit.
  // The optional backslash may itself be that unit.
  fn matches_at(pos : Int32) -> Bool {
    line.get(pos) is Some(c) &&
    !(c is ('\n' | '\r' | '\u{2028}' | '\u{2029}')) &&
    line.get(pos + 1) == Some('\'')
  }
  if line.get(start) == Some('\\') && matches_at(start + 1) {
    start + 3
  } else if matches_at(start) {
    start + 2
  } else {
    start
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  first_column : Bool,
  indented : () -> Bool,
  current : (Int32) -> String,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if first_column {
    self.context = Initial
  }
  guard line.get(pos) is Some(c) else {
    return (if pos < 0 { pos + 1 } else { pos }, None)
  }
  if @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if @lexer.ascii_word(c) {
    let mut end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
    if self.ez80 && line.get(end) == Some('.') {
      end = @lexer.take_while(line, end + 1, @lexer.ascii_word)
    }
    // Unindented labels have no style. At this point the longest word has
    // already been consumed, so no number can start at the following offset.
    return (end, if indented() { self.word_style(current(end)) } else { None })
  }
  let next = pos + 1
  match c {
    ';' => (line.length(), Some("comment"))
    '"' => {
      let (end, _) = @lexer.quoted_end(line, next, '"')
      (end, Some("string"))
    }
    '\'' => {
      let end = char_literal_end(line, next)
      (end, if end > next { Some("number") } else { None })
    }
    '.' | '#' if c == '.' || sol => {
      self.context = Initial
      let end = @lexer.take_while(line, next, @lexer.ascii_word)
      (end, if end > next { Some("def") } else { None })
    }
    '$' => {
      let end = @lexer.take_while(line, next, u => {
        u is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
      })
      (end, if end > next { Some("number") } else { None })
    }
    '%' => {
      let end = @lexer.take_while(line, next, u => u is ('0' | '1'))
      (end, if end > next { Some("number") } else { None })
    }
    _ => (pos + width(c), None)
  }
}

///|
/// Tokenize one Z80 or eZ80 assembly line. Instruction operands on an
/// indented line share context; a new line starts in label context.
///
/// ```mbt check
/// test {
///   assert_eq(@z80.tokenize_line("  ld a,10")[2].style, None)
///   assert_eq(@z80.tokenize_line("  ld a,10")[3].style, Some("var2"))
/// }
/// ```
pub fn tokenize_line(
  line : String,
  ez80~ : Bool = false,
) -> Array[@tokenizer.Span] {
  let state = { ez80, context: Initial, }
  let indented = line.get(0) is Some(c) && @tokenizer.is_space(c)
  @tokenizer.spans(line, pos => {
    state.read_token(
      line,
      pos,
      pos == 0,
      pos == 0,
      () => indented,
      end => line[pos:end].to_owned(),
      @tokenizer.scalar_width,
    )
  }).collect()
}

///|
/// Tokenize a document into line-relative UTF-16 spans at Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @z80.tokenize("  lea.lil ix\r\n", ez80=true)[0][1].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn tokenize(
  text : String,
  ez80~ : Bool = false,
) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(line => tokenize_line(line, ez80~)).collect()
}
