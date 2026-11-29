// Pascal mode (port of mode/pascal/pascal.js).

///|
let keywords : Set[String] = Set::from_iter(
  ("absolute and array asm begin case const constructor destructor div do " +
  "downto else end file for function goto if implementation in inherited " +
  "inline interface label mod nil not object of operator or packed procedure " +
  "program record reintroduce repeat self set shl shr string then to type " +
  "unit until uses var while with xor as class dispinterface except exports " +
  "finalization finally initialization inline is library on out packed " +
  "property raise resourcestring threadvar try absolute abstract alias " +
  "assembler bitpacked break cdecl continue cppdecl cvar default deprecated " +
  "dynamic enumerator experimental export external far far16 forward generic " +
  "helper implements index interrupt iocheck local message name near " +
  "nodefault noreturn nostackframe oldfpccall otherwise overload override " +
  "pascal platform private protected public published read register " +
  "reintroduce result safecall saveregisters softfloat specialize static " +
  "stdcall stored strict unaligned unimplemented varargs virtual write")
  .split(" ")
  .map(word => word.to_owned()),
)

///|
priv enum Body {
  Quoted(UInt16)
  Comment(String)
}

///|
pub struct State {
  priv mut continuation : Body?
}

///|
pub fn State::new() -> State {
  { continuation: None, }
}

///|
fn State::read_body(
  self : State,
  body : Body,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  match body {
    Comment(close) => {
      let rest = line.clamped_view(start=pos)
      match rest.find(close) {
        Some(offset) => {
          self.continuation = None
          (rest.start_offset() + offset + close.length(), Some("comment"))
        }
        None => {
          self.continuation = Some(body)
          (line.length(), Some("comment"))
        }
      }
    }
    Quoted(quote) => {
      let mut escaped = false
      for i in pos..<line.length() {
        let c = line[i]
        if c == quote && !escaped {
          self.continuation = None
          return (i + 1, Some("string"))
        }
        escaped = !escaped && c == '\\'
      }
      self.continuation = if escaped { Some(body) } else { None }
      (line.length(), Some("string"))
    }
  }
}

///|
fn word_unit(c : UInt16) -> Bool {
  match c {
    'A'..<='Z' | 'a'..<='z' | '0'..<='9' | '_' => true
    _ => false
  }
}

///|
fn operator_unit(c : UInt16) -> Bool {
  "+-*&%=<>!?|/".contains_code_unit(c)
}

///|
fn take_while(line : String, pos : Int32, accept : (UInt16) -> Bool) -> Int32 {
  for i = pos; i < line.length(); i = i + 1 {
    guard accept(line[i]) else { break i }
  } nobreak {
    line.length()
  }
}

///|
fn word_style(lower : String) -> String {
  if keywords.contains(lower) {
    "keyword"
  } else if lower == "null" {
    "atom"
  } else {
    "variable"
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
  lowercase_word : (Int32) -> String,
) -> (Int32, String?) {
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos {
    return (end, None)
  }
  if self.continuation is Some(body) {
    return self.read_body(body, line, pos)
  }
  guard line.get(pos) is Some(c) else {
    return (pos, Some(word_style(lowercase_word(pos))))
  }
  let end = pos + width(c)
  match c {
    '"' | '\'' => self.read_body(Quoted(c), line, end)
    '{' => self.read_body(Comment("}"), line, end)
    '(' if line.get(end) == Some('*') =>
      self.read_body(Comment("*)"), line, end + 1)
    '[' | ']' | '(' | ')' | ',' | ';' | ':' | '.' => (end, None)
    '0'..<='9' =>
      (take_while(line, end, u => word_unit(u) || u == '.'), Some("number"))
    '/' if line.get(end) == Some('/') => (line.length(), Some("comment"))
    _ if operator_unit(c) =>
      (take_while(line, end, operator_unit), Some("operator"))
    _ => {
      let end = take_while(line, end, u => word_unit(u) || u == '$')
      (end, Some(word_style(lowercase_word(end))))
    }
  }
}

///|
/// Tokenize a source line. Reuse the state across lines for comments and
/// strings continued with a trailing backslash.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, start => {
    self.read_token(line, start, @tokenizer.scalar_width, end => {
      line.clamped_view(start~, end~).to_owned().to_lower()
    })
  }).collect()
}

///|
/// Tokenize a Pascal document. For example, `@pascal.tokenize("END.")[0][0]`
/// has style `Some("keyword")` and UTF-16 offsets `[0, 3)`.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
