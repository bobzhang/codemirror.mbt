// Octave mode (port of mode/octave/octave.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b")
}

///|
let single_operators : RegExp = RegExp::new("^[\\+\\-\\*/&|\\^~<>!@'\\\\]")

///|
let single_delimiters : RegExp = RegExp::new("^[\\(\\[\\{\\},:=;\\.]")

///|
let double_operators : RegExp = RegExp::new(
  "^((==)|(~=)|(<=)|(>=)|(<<)|(>>)|(\\.[\\+\\-\\*/\\^\\\\]))",
)

///|
let double_delimiters : RegExp = RegExp::new(
  "^((!=)|(\\+=)|(\\-=)|(\\*=)|(/=)|(&=)|(\\|=)|(\\^=))",
)

///|
let triple_delimiters : RegExp = RegExp::new("^((>>=)|(<<=))")

///|
let expression_end : RegExp = RegExp::new("^[\\]\\)]")

///|
let identifiers : RegExp = RegExp::new(
  "^[_A-Za-z\\xa1-\\uffff][_A-Za-z0-9\\xa1-\\uffff]*",
)

///|
let builtins : RegExp = word_regexp([
  "error", "eval", "function", "abs", "acos", "atan", "asin", "cos", "cosh", "exp",
  "log", "prod", "sum", "log10", "max", "min", "sign", "sin", "sinh", "sqrt", "tan",
  "reshape", "break", "zeros", "default", "margin", "round", "ones", "rand", "syn",
  "ceil", "floor", "size", "clear", "zeros", "eye", "mean", "std", "cov", "det",
  "eig", "inv", "norm", "rank", "trace", "expm", "logm", "sqrtm", "linspace", "plot",
  "title", "xlabel", "ylabel", "legend", "text", "grid", "meshgrid", "mesh", "num2str",
  "fft", "ifft", "arrayfun", "cellfun", "input", "fliplr", "flipud", "ismember",
])

///|
let keywords : RegExp = word_regexp([
  "return", "case", "switch", "else", "elseif", "end", "endif", "endfunction", "if",
  "otherwise", "do", "for", "while", "try", "catch", "classdef", "properties", "events",
  "methods", "global", "persistent", "endfor", "endwhile", "printf", "sprintf", "disp",
  "until", "continue", "pkg",
])

///|
let nan_re : RegExp = word_regexp(["nan", "NaN", "inf", "Inf"])

///|
let comment_end_re : RegExp = RegExp::new("^.*%}")

///|
let comment_start_re : RegExp = RegExp::new("^[%#]")

///|
let number_start_re : RegExp = RegExp::new("^[0-9\\.+-]")

///|
let hex_re : RegExp = RegExp::new("^[+-]?0x[0-9a-fA-F]+[ij]?")

///|
let float_re : RegExp = RegExp::new("^[+-]?\\d*\\.\\d+([EeDd][+-]?\\d+)?[ij]?")

///|
let int_re : RegExp = RegExp::new("^[+-]?\\d+([EeDd][+-]?\\d+)?[ij]?")

///|
let dq_re : RegExp = RegExp::new("^\"(?:[^\"]|\"\")*(\"|$)")

///|
let sq_re : RegExp = RegExp::new("^'(?:[^']|'')*('|$)")

///|
priv enum Tok {
  Base
  Transpose
  Comment
}

///|
priv struct OctaveState {
  mut tokenize : Tok
}

///|
fn token_base(stream : @mode.StringStream, state : OctaveState) -> String? {
  // whitespaces
  if stream.eat_space() {
    return None
  }
  // Handle one line Comments
  if stream.match_str("%{") {
    state.tokenize = Comment
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.matches(comment_start_re) {
    stream.skip_to_end()
    return Some("comment")
  }
  // Handle Number Literals
  if stream.matches(number_start_re, consume=false) {
    if stream.matches(hex_re) ||
      stream.matches(float_re) ||
      stream.matches(int_re) {
      return Some("number")
    }
  }
  if stream.matches(nan_re) {
    return Some("number")
  }
  // Handle Strings
  let m = match stream.match_re(dq_re) {
    Some(m) => Some(m)
    None => stream.match_re(sq_re)
  }
  match m {
    Some(m) =>
      return Some(
        if m.group(1) is Some(q) && q != "" {
          "string"
        } else {
          "string error"
        },
      )
    None => ()
  }
  // Handle words
  if stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(builtins) {
    return Some("builtin")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  if stream.matches(single_operators) || stream.matches(double_operators) {
    return Some("operator")
  }
  if stream.matches(single_delimiters) ||
    stream.matches(double_delimiters) ||
    stream.matches(triple_delimiters) {
    return None
  }
  if stream.matches(expression_end) {
    state.tokenize = Transpose
    return None
  }
  // Handle non-detected items
  ignore(stream.next())
  Some("error")
}

///|
impl @mode.ModeState for OctaveState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for OctaveState with fn token(self, stream) {
  let state = self
  let style = match state.tokenize {
    Base => token_base(stream, state)
    Transpose =>
      if !stream.sol() && stream.peek() == Some("'") {
        ignore(stream.next())
        state.tokenize = Base
        Some("operator")
      } else {
        state.tokenize = Base
        token_base(stream, state)
      }
    Comment => {
      if stream.matches(comment_end_re) {
        state.tokenize = Base
      } else {
        stream.skip_to_end()
      }
      Some("comment")
    }
  }
  if style == Some("number") || style == Some("variable") {
    state.tokenize = Transpose
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("octave", (_, _) => {
    @mode.Mode::new(
      "octave",
      _ => {
        let st : OctaveState = { tokenize: Base, }
        st
      },
      line_comment="%",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-octave", @mode.ModeSpec::new("octave"))
}

///|
fn init {
  register()
}
