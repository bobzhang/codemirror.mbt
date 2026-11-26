// Pascal mode (port of mode/pascal/pascal.js).

///|
using @js {type RegExp}

///|
let keywords : Map[String, Unit] = {
  let m = Map([])
  for
    w in @js.str_split(
      "absolute and array asm begin case const constructor destructor div do " +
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
      "stdcall stored strict unaligned unimplemented varargs virtual write",
      " ",
    ) {
    m[w] = ()
  }
  m
}

///|
let operator_re : RegExp = RegExp::new("[+\\-*&%=<>!?|\\/]")

///|
let punc_re : RegExp = RegExp::new("[\\[\\]\\(\\),;\\:\\.]")

///|
let digit_re : RegExp = RegExp::new("\\d")

///|
let number_re : RegExp = RegExp::new("[\\w\\.]")

///|
let word_re : RegExp = RegExp::new("[\\w\\$_]")

///|
priv enum Tok {
  Str(String)
  Comment
  CommentBraces
}

///|
priv struct PascalState {
  mut tokenize : Tok?
  /// Never set by the original; `#` directives are thus never recognized.
  start_of_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : PascalState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == "#" && state.start_of_line {
    stream.skip_to_end()
    return Some("meta")
  }
  if ch == "\"" || ch == "'" {
    state.tokenize = Some(Str(ch))
    return run(Str(ch), stream, state)
  }
  if ch == "(" && stream.eat("*") is Some(_) {
    state.tokenize = Some(Comment)
    return run(Comment, stream, state)
  }
  if ch == "{" {
    state.tokenize = Some(CommentBraces)
    return run(CommentBraces, stream, state)
  }
  if punc_re.matches(ch) {
    return None
  }
  if digit_re.matches(ch) {
    ignore(stream.eat_while_re(number_re))
    return Some("number")
  }
  if ch == "/" {
    if stream.eat("/") is Some(_) {
      stream.skip_to_end()
      return Some("comment")
    }
  }
  if operator_re.matches(ch) {
    ignore(stream.eat_while_re(operator_re))
    return Some("operator")
  }
  ignore(stream.eat_while_re(word_re))
  let cur = @js.to_lower(stream.current())
  if keywords.contains(cur) {
    return Some("keyword")
  }
  if cur == "null" {
    return Some("atom")
  }
  Some("variable")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : PascalState) -> String? {
  match tok {
    Str(quote) => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == quote && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end || !escaped {
        state.tokenize = None
      }
      Some("string")
    }
    Comment => {
      let mut maybe_end = false
      while stream.next() is Some(ch) {
        if ch == ")" && maybe_end {
          state.tokenize = None
          break
        }
        maybe_end = ch == "*"
      }
      Some("comment")
    }
    CommentBraces => {
      while stream.next() is Some(ch) {
        if ch == "}" {
          state.tokenize = None
          break
        }
      }
      Some("comment")
    }
  }
}

///|
impl @mode.ModeState for PascalState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for PascalState with fn token(self, stream) {
  if stream.eat_space() {
    return None
  }
  match self.tokenize {
    Some(t) => run(t, stream, self)
    None => token_base(stream, self)
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pascal", (_, _) => {
    @mode.Mode::new(
      "pascal",
      _ => {
        let st : PascalState = { tokenize: None, start_of_line: false, }
        st
      },
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-pascal", @mode.ModeSpec::new("pascal"))
}

///|
fn init {
  register()
}
