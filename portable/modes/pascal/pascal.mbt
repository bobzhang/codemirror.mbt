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
struct State {
  mut continuation : Body?
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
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
      let (end, continued) = @lexer.quoted_end(line, pos, quote)
      self.continuation = if continued { Some(body) } else { None }
      (end, Some("string"))
    }
  }
}

///|
fn operator_unit(c : UInt16) -> Bool {
  "+-*&%=<>!?|/".contains_code_unit(c)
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
pub fn State::read_code_unit(
  self : State,
  input : @lexer.Input,
  pos : Int32,
) -> (Int32, String?) {
  let line = input.line
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos {
    return (end, None)
  }
  if self.continuation is Some(body) {
    return self.read_body(body, line, pos)
  }
  guard line.get(pos) is Some(c) else {
    return (pos, Some(word_style((input.lowercase_word)(pos, pos))))
  }
  let end = pos + (input.width)(c)
  match c {
    '"' | '\'' => self.read_body(Quoted(c), line, end)
    '{' => self.read_body(Comment("}"), line, end)
    '(' if line.get(end) == Some('*') =>
      self.read_body(Comment("*)"), line, end + 1)
    '[' | ']' | '(' | ')' | ',' | ';' | ':' | '.' => (end, None)
    '0'..<='9' =>
      (
        @lexer.take_while(line, end, u => @lexer.ascii_word(u) || u == '.'),
        Some("number"),
      )
    '/' if line.get(end) == Some('/') => (line.length(), Some("comment"))
    _ if operator_unit(c) =>
      (@lexer.take_while(line, end, operator_unit), Some("operator"))
    _ => {
      let end = @lexer.take_while(line, end, u => {
        @lexer.ascii_word(u) || u == '$'
      })
      (end, Some(word_style((input.lowercase_word)(pos, end))))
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
  @lexer.tokenize_line(line, (input, pos) => self.read_code_unit(input, pos))
}

///|
/// Tokenize a Pascal document. For example, `@pascal.tokenize("END.")[0][0]`
/// has style `Some("keyword")` and UTF-16 offsets `[0, 3)`.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
