// VBScript mode (port of mode/vbscript/vbscript.js).

///|
using @js {type RegExp}

///|
let single_operators : RegExp = RegExp::new("^[\\+\\-\\*/&\\\\\\^<>=]")

///|
let double_operators : RegExp = RegExp::new("^((<>)|(<=)|(>=))")

///|
let single_delimiters : RegExp = RegExp::new("^[\\.,]")

///|
let brackets : RegExp = RegExp::new("^[\\(\\)]")

///|
let identifiers : RegExp = RegExp::new("^[A-Za-z][_A-Za-z0-9]*")

///|
let number_start_re : RegExp = RegExp::new("^((&H)|(&O))?[0-9\\.]", flags="i")

///|
let number_ident_re : RegExp = RegExp::new(
  "^((&H)|(&O))?[0-9\\.]+[a-z_]",
  flags="i",
)

///|
let float_res : Array[RegExp] = [
  RegExp::new("^\\d*\\.\\d+", flags="i"),
  RegExp::new("^\\d+\\.\\d*"),
  RegExp::new("^\\.\\d+"),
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
priv struct Conf {
  indent_unit : Int32
  builtin_objs : RegExp
  known : RegExp
  known_words : Array[String]
  single_line_string_errors : Bool
}

///|
priv struct VbsState {
  conf : Conf
  mut string_delim : String?
  mut current_indent : Int32
  mut next_line_indent : Int32
  mut do_in_current_line : Bool
}

///|
fn token_base(stream : @mode.StringStream, state : VbsState) -> String? {
  let conf = state.conf
  if stream.eat_space() {
    return Some("space")
  }
  if stream.peek() == Some("'") {
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.matches(comment) {
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.matches(number_start_re, consume=false) &&
    !stream.matches(number_ident_re, consume=false) {
    if float_res.iter().any(r => stream.matches(r)) {
      ignore(stream.eat_re(j_re))
      return Some("number")
    }
    let mut int_literal = false
    if stream.matches(hex_re) || stream.matches(oct_re) {
      int_literal = true
    } else if stream.matches(dec_re) {
      ignore(stream.eat_re(j_re))
      int_literal = true
    } else if stream.matches(zero_re) {
      int_literal = true
    }
    if int_literal {
      ignore(stream.eat_re(l_re))
      return Some("number")
    }
  }
  if stream.match_str("\"") {
    state.string_delim = Some(stream.current())
    return token_string(stream.current(), stream, state)
  }
  if stream.matches(double_operators) ||
    stream.matches(single_operators) ||
    stream.matches(word_operators) {
    return Some("operator")
  }
  if stream.matches(single_delimiters) {
    return None
  }
  if stream.matches(brackets) {
    return Some("bracket")
  }
  if stream.matches(no_indent_words) {
    state.do_in_current_line = true
    return Some("keyword")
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
    if !state.do_in_current_line {
      state.current_indent -= 1
    } else {
      state.do_in_current_line = false
    }
    return Some("keyword")
  }
  if stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(atoms) {
    return Some("atom")
  }
  if stream.matches(conf.known) {
    return Some("variable-2")
  }
  if stream.matches(builtin_funcs) {
    return Some("builtin")
  }
  if stream.matches(conf.builtin_objs) {
    return Some("variable-2")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  ignore(stream.next())
  Some("error")
}

///|
fn token_string(
  delimiter : String,
  stream : @mode.StringStream,
  state : VbsState,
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
    if state.conf.single_line_string_errors {
      return Some("error")
    } else {
      state.string_delim = None
    }
  }
  Some("string")
}

///|
fn tokenize(stream : @mode.StringStream, state : VbsState) -> String? {
  match state.string_delim {
    Some(d) => token_string(d, stream, state)
    None => token_base(stream, state)
  }
}

///|
impl @mode.ModeState for VbsState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for VbsState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    state.current_indent += state.next_line_indent
    state.next_line_indent = 0
    state.do_in_current_line = false
  }
  let mut style = tokenize(stream, state)
  if stream.current() == "." {
    style = tokenize(stream, state)
    let current = stream.current()
    style = match style {
      Some(s) if @js.str_slice(s, 0, 8) == "variable" ||
        s == "builtin" ||
        s == "keyword" => {
        let mut s = if s == "builtin" || s == "keyword" {
          "variable"
        } else {
          s
        }
        if state.conf.known_words.contains(
            @js.str_slice(current, 1, current.length()),
          ) {
          s = "variable-2"
        }
        Some(s)
      }
      _ => Some("error")
    }
  }
  if style == Some("space") {
    None
  } else {
    style
  }
}

///|
impl @mode.ModeState for VbsState with fn indent(self, text_after, _line) {
  let true_text = trim_re.replace(text_after, "")
  if closing.matches(true_text) ||
    double_closing.matches(true_text) ||
    middle.matches(true_text) {
    return Some(self.conf.indent_unit * (self.current_indent - 1))
  }
  if self.current_indent < 0 {
    return Some(0)
  }
  Some(self.current_indent * self.conf.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vbscript", (config, spec) => {
    let is_asp = config.extra.get("isASP") is Some(True)
    let conf : Conf = {
      indent_unit: config.indent_unit,
      builtin_objs: if is_asp {
        asp_builtin_objs
      } else {
        plain_builtin_objs
      },
      known: if is_asp {
        asp_known
      } else {
        plain_known
      },
      known_words: if is_asp {
        asp_known_words
      } else {
        plain_known_words
      },
      single_line_string_errors: spec.get_bool("singleLineStringErrors"),
    }
    @mode.Mode::new(
      "vbscript",
      _ => {
        let st : VbsState = {
          conf,
          string_delim: None,
          current_indent: 0,
          next_line_indent: 0,
          do_in_current_line: false,
        }
        st
      },
      has_indent=true,
      electric_chars="dDpPtTfFeE ",
    )
  })
  @mode.define_mime("text/vbscript", @mode.ModeSpec::new("vbscript"))
}

///|
fn init {
  register()
}
