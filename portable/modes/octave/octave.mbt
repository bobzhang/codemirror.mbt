///|
let builtins : Set[String] = Set::from_array([
  "error", "eval", "function", "abs", "acos", "atan", "asin", "cos", "cosh", "exp",
  "log", "prod", "sum", "log10", "max", "min", "sign", "sin", "sinh", "sqrt", "tan",
  "reshape", "break", "zeros", "default", "margin", "round", "ones", "rand", "syn",
  "ceil", "floor", "size", "clear", "zeros", "eye", "mean", "std", "cov", "det",
  "eig", "inv", "norm", "rank", "trace", "expm", "logm", "sqrtm", "linspace", "plot",
  "title", "xlabel", "ylabel", "legend", "text", "grid", "meshgrid", "mesh", "num2str",
  "fft", "ifft", "arrayfun", "cellfun", "input", "fliplr", "flipud", "ismember",
])

///|
let keywords : Set[String] = Set::from_array([
  "return", "case", "switch", "else", "elseif", "end", "endif", "endfunction", "if",
  "otherwise", "do", "for", "while", "try", "catch", "classdef", "properties", "events",
  "methods", "global", "persistent", "endfor", "endwhile", "printf", "sprintf", "disp",
  "until", "continue", "pkg",
])

///|
let longest_reserved : Int32 = keywords
  .iter()
  .concat(builtins.iter())
  .fold(init=3, (n, s) => n.max(s.length()))

///|
priv enum Phase {
  Base
  Transpose
  Comment
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start an Octave source document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, }
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, start : Int32) -> Int32? {
  let from = if line.get(start) is Some('+' | '-') { start + 1 } else { start }
  if line.get(from) == Some('0') && line.get(from + 1) == Some('x') {
    let end = @lexer.take_while(line, from + 2, c => {
      digit(c) || c is ('A'..<='F' | 'a'..<='f')
    })
    if end > from + 2 {
      return Some(if line.get(end) is Some('i' | 'j') { end + 1 } else { end })
    }
  }
  let digits = @lexer.take_while(line, from, digit)
  let mut end = digits
  if line.get(end) == Some('.') && line.get(end + 1) is Some(c) && digit(c) {
    end = @lexer.take_while(line, end + 1, digit)
  } else if digits == from {
    return None
  }
  if line.get(end) is Some('e' | 'E' | 'd' | 'D') {
    let exp = if line.get(end + 1) is Some('+' | '-') {
      end + 2
    } else {
      end + 1
    }
    let after = @lexer.take_while(line, exp, digit)
    if after > exp {
      end = after
    }
  }
  Some(if line.get(end) is Some('i' | 'j') { end + 1 } else { end })
}

///|
fn string_end(line : String, start : Int32, q : UInt16) -> (Int32, String?) {
  for i = start + 1; i < line.length(); {
    if line[i] == q {
      if line.get(i + 1) != Some(q) {
        return (i + 1, Some("string"))
      }
      continue i + 2
    }
    continue i + 1
  }
  (line.length(), Some("string error"))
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
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let start = slice_index(line, pos)
  if self.phase is Comment {
    let mut last = None
    for i in start..<line.length() {
      match line[i] {
        '\n' | '\r' | '\u2028' | '\u2029' => break
        '%' if line.get(i + 1) == Some('}') => last = Some(i + 2)
        _ => ()
      }
    }
    if last is Some(end) {
      self.phase = Base
      return (pos + (end - start), Some("comment"))
    }
    return (line.length(), Some("comment"))
  }
  if self.phase is Transpose {
    self.phase = Base
    if !sol && line.get(pos) == Some('\'') {
      return (pos + 1, Some("operator"))
    }
  }
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let ch = line.get(start)
  if ch is Some('%' | '#') {
    if ch == Some('%') && line.get(start + 1) == Some('{') {
      self.phase = Comment
    }
    return (line.length(), Some("comment"))
  }
  if ch is Some('0'..<='9' | '.' | '+' | '-') &&
    number_end(line, start) is Some(end) {
    self.phase = Transpose
    return (pos + (end - start), Some("number"))
  }
  if ch is Some('\'' | '"' as q) {
    let (end, style) = string_end(line, start, q)
    return (pos + (end - start), style)
  }
  if ch is Some(c) &&
    (c >= 0x00A1 || c == '_' || c is ('a'..<='z' | 'A'..<='Z')) {
    let ascii_end = @lexer.take_while(line, start, @lexer.ascii_word)
    if start < ascii_end && ascii_end - start <= longest_reserved {
      let word = line[start:ascii_end].to_owned()
      if word is ("nan" | "NaN" | "inf" | "Inf") {
        self.phase = Transpose
        return (pos + (ascii_end - start), Some("number"))
      }
      if keywords.contains(word) {
        return (pos + (ascii_end - start), Some("keyword"))
      }
      if builtins.contains(word) {
        return (pos + (ascii_end - start), Some("builtin"))
      }
    }
    let end = @lexer.take_while(line, ascii_end, c => {
      c >= 0x00A1 || @lexer.ascii_word(c)
    })
    self.phase = Transpose
    return (pos + (end - start), Some("variable"))
  }
  // Single operators take precedence in the pinned mode, including the
  // first unit of compound assignments. Only == and dotted operators survive.
  match ch {
    Some('=') if line.get(start + 1) == Some('=') => (pos + 2, Some("operator"))
    Some('.') if line.get(start + 1) is Some('+' | '-' | '*' | '/' | '^' | '\\') =>
      (pos + 2, Some("operator"))
    Some(
      '+'
      | '-'
      | '*'
      | '/'
      | '&'
      | '|'
      | '^'
      | '~'
      | '<'
      | '>'
      | '!'
      | '@'
      | '\\',
    ) => (pos + 1, Some("operator"))
    Some('(' | '[' | '{' | '}' | ',' | ':' | '=' | ';' | '.') => (pos + 1, None)
    Some(']' | ')') => {
      self.phase = Transpose
      (pos + 1, None)
    }
    _ => (if pos < line.length() { pos + 1 } else { pos }, Some("error"))
  }
}

///|
/// Highlight one line, preserving multiline comments and transpose state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => self.read_token(line, pos, pos == 0)).collect()
}

///|
/// Highlight an Octave document, returning line-relative UTF-16 spans.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}
