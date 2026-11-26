// Visual Basic mode (port of mode/vb/vb.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b", flags="i")
}

///|
let single_operators : RegExp = RegExp::new("^[\\+\\-\\*/%&\\\\|\\^~<>!]")

///|
let single_delimiters : RegExp = RegExp::new("^[\\(\\)\\[\\]\\{\\}@,:`=;\\.]")

///|
let double_operators : RegExp = RegExp::new(
  "^((==)|(<>)|(<=)|(>=)|(<>)|(<<)|(>>)|(//)|(\\*\\*))",
)

///|
let double_delimiters : RegExp = RegExp::new(
  "^((\\+=)|(\\-=)|(\\*=)|(%=)|(/=)|(&=)|(\\|=)|(\\^=))",
)

///|
let triple_delimiters : RegExp = RegExp::new("^((//=)|(>>=)|(<<=)|(\\*\\*=))")

///|
let identifiers : RegExp = RegExp::new("^[_A-Za-z][_A-Za-z0-9]*")

///|
let opening_keywords : Array[String] = [
  "class", "module", "sub", "enum", "select", "while", "if", "function", "get", "set",
  "property", "try", "structure", "synclock", "using", "with",
]

///|
let middle_keywords : Array[String] = [
  "else", "elseif", "case", "catch", "finally",
]

///|
let end_keywords : Array[String] = ["next", "loop"]

///|
let operator_keywords : Array[String] = [
  "and", "andalso", "or", "orelse", "xor", "in", "not", "is", "isnot", "like",
]

///|
let word_operators : RegExp = word_regexp(operator_keywords)

///|
let keywords : RegExp = word_regexp(common_keywords)

///|
let types : RegExp = word_regexp(common_types)

///|
let opening : RegExp = word_regexp(opening_keywords)

///|
let middle : RegExp = word_regexp(middle_keywords)

///|
let closing : RegExp = word_regexp(end_keywords)

///|
let double_closing : RegExp = word_regexp(["end"])

///|
let do_opening : RegExp = word_regexp(["do"])

///|
let number_start_re : RegExp = RegExp::new(
  "^((&H)|(&O))?[0-9\\.a-f]",
  flags="i",
)

///|
let float_res : Array[RegExp] = [
  RegExp::new("^\\d*\\.\\d+F?", flags="i"),
  RegExp::new("^\\d+\\.\\d*F?"),
  RegExp::new("^\\.\\d+F?"),
]

///|
let j_re : RegExp = RegExp::new("J", flags="i")

///|
let l_re : RegExp = RegExp::new("L", flags="i")

///|
let hex_re : RegExp = RegExp::new("^&H[0-9a-f]+", flags="i")

///|
let oct_re : RegExp = RegExp::new("^&O[0-7]+", flags="i")

///|
let dec_re : RegExp = RegExp::new("^[1-9]\\d*F?")

///|
let zero_re : RegExp = RegExp::new("^0(?![\\dx])", flags="i")

///|
let not_quote_re : RegExp = RegExp::new("[^'\"]")

///|
let quote_re : RegExp = RegExp::new("['\"]")

///|
let trim_re : RegExp = RegExp::new("^\\s+|\\s+$", flags="g")

///|
priv struct VbState {
  indent_unit : Int32
  single_line_string_errors : Bool
  /// The open string's delimiter, if inside a string.
  mut string_delim : String?
  mut current_indent : Int32
  mut next_line_indent : Int32
  mut do_in_current_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : VbState) -> String? {
  if stream.eat_space() {
    return None
  }
  let ch = stream.peek()
  // Handle Comments
  if ch == Some("'") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Handle Number Literals
  if stream.matches(number_start_re, consume=false) {
    // Floats
    if float_res.iter().any(r => stream.matches(r)) {
      // Float literals may be "imaginary"
      ignore(stream.eat_re(j_re))
      return Some("number")
    }
    // Integers
    let mut int_literal = false
    if stream.matches(hex_re) || stream.matches(oct_re) {
      int_literal = true
    } else if stream.matches(dec_re) {
      // Decimal literals may be "imaginary"
      ignore(stream.eat_re(j_re))
      int_literal = true
    } else if stream.matches(zero_re) {
      // Zero by itself with no other piece of number.
      int_literal = true
    }
    if int_literal {
      // Integer literals may be "long"
      ignore(stream.eat_re(l_re))
      return Some("number")
    }
  }
  // Handle Strings
  if stream.match_str("\"") {
    state.string_delim = Some(stream.current())
    return token_string(stream.current(), stream, state)
  }
  // Handle operators and Delimiters
  if stream.matches(triple_delimiters) || stream.matches(double_delimiters) {
    return None
  }
  if stream.matches(double_operators) ||
    stream.matches(single_operators) ||
    stream.matches(word_operators) {
    return Some("operator")
  }
  if stream.matches(single_delimiters) {
    return None
  }
  if stream.matches(do_opening) {
    state.current_indent += 1
    state.do_in_current_line = true
    return Some("keyword")
  }
  if stream.matches(opening) {
    if !state.do_in_current_line {
      state.current_indent += 1
    } else {
      state.do_in_current_line = false
    }
    return Some("keyword")
  }
  if stream.matches(middle) {
    return Some("keyword")
  }
  if stream.matches(double_closing) {
    state.current_indent -= 2
    return Some("keyword")
  }
  if stream.matches(closing) {
    state.current_indent -= 1
    return Some("keyword")
  }
  if stream.matches(types) || stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  Some("error")
}

///|
fn token_string(
  delimiter : String,
  stream : @mode.StringStream,
  state : VbState,
) -> String? {
  let singleline = delimiter.length() == 1
  while !stream.eol() {
    ignore(stream.eat_while_re(not_quote_re))
    if stream.match_str(delimiter) {
      state.string_delim = None
      return Some("string")
    } else {
      ignore(stream.eat_re(quote_re))
    }
  }
  if singleline {
    if state.single_line_string_errors {
      return Some("error")
    } else {
      state.string_delim = None
    }
  }
  Some("string")
}

///|
fn tokenize(stream : @mode.StringStream, state : VbState) -> String? {
  match state.string_delim {
    Some(d) => token_string(d, stream, state)
    None => token_base(stream, state)
  }
}

///|
impl @mode.ModeState for VbState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for VbState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.current_indent += state.next_line_indent
    state.next_line_indent = 0
    state.do_in_current_line = false
  }
  let style = tokenize(stream, state)
  let current = stream.current()
  // Handle '.' connected identifiers
  if current == "." {
    let style = tokenize(stream, state)
    return if style == Some("variable") {
      Some("variable")
    } else {
      Some("error")
    }
  }
  if current != "" && @js.str_index_of("[({", current, 0) != -1 {
    state.current_indent += 1
  }
  if current != "" && @js.str_index_of("])}", current, 0) != -1 {
    state.current_indent -= 1
  }
  style
}

///|
impl @mode.ModeState for VbState with fn indent(self, text_after, _line) {
  let true_text = trim_re.replace(text_after, "")
  if closing.matches(true_text) ||
    double_closing.matches(true_text) ||
    middle.matches(true_text) {
    return Some(self.indent_unit * (self.current_indent - 1))
  }
  if self.current_indent < 0 {
    return Some(0)
  }
  Some(self.current_indent * self.indent_unit)
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for
    list in [
      opening_keywords, middle_keywords, end_keywords, operator_keywords, common_keywords,
      common_types,
    ] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "vb", hint)
  @mode.define_mode("vb", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "vb",
      _ => {
        let st : VbState = {
          indent_unit: config.indent_unit,
          single_line_string_errors,
          string_delim: None,
          current_indent: 0,
          next_line_indent: 0,
          do_in_current_line: false,
        }
        st
      },
      has_indent=true,
      electric_chars="dDpPtTfFeE ",
      line_comment="'",
    )
  })
  @mode.define_mime("text/x-vb", @mode.ModeSpec::new("vb"))
}

///|
fn init {
  register()
}
