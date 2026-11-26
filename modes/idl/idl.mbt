// IDL (Interactive Data Language) mode (port of mode/idl/idl.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b", flags="i")
}

///|
let builtins : RegExp = word_regexp(builtin_array)

///|
let keywords : RegExp = word_regexp(keyword_array)

///|
let identifiers : RegExp = RegExp::new(
  "^[_a-z\\xa1-\\uffff][_a-z0-9\\xa1-\\uffff]*",
  flags="i",
)

///|
let single_operators : RegExp = RegExp::new("[+\\-*&=<>\\/@#~$]")

///|
let bool_operators : RegExp = RegExp::new(
  "(and|or|eq|lt|le|gt|ge|ne|not)",
  flags="i",
)

///|
let number_start_re : RegExp = RegExp::new("^[0-9\\.+-]")

///|
let number_res : Array[RegExp] = [
  RegExp::new("^[+-]?0x[0-9a-fA-F]+"),
  RegExp::new("^[+-]?\\d*\\.\\d+([EeDd][+-]?\\d+)?"),
  RegExp::new("^[+-]?\\d+([EeDd][+-]?\\d+)?"),
]

///|
let dq_re : RegExp = RegExp::new("^\"([^\"]|(\"\"))*\"")

///|
let sq_re : RegExp = RegExp::new("^'([^']|(''))*'")

///|
fn token_base(stream : @mode.StringStream) -> String? {
  // whitespaces
  if stream.eat_space() {
    return None
  }
  // Handle one line Comments
  if stream.match_str(";") {
    stream.skip_to_end()
    return Some("comment")
  }
  // Handle Number Literals
  if stream.matches(number_start_re, consume=false) {
    if number_res.iter().any(r => stream.matches(r)) {
      return Some("number")
    }
  }
  // Handle Strings
  if stream.matches(dq_re) || stream.matches(sq_re) {
    return Some("string")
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
  if stream.matches(single_operators) || stream.matches(bool_operators) {
    return Some("operator")
  }
  // Handle non-detected items
  ignore(stream.next())
  None
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [builtin_array, keyword_array] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "idl", hint)
  @mode.define_mode("idl", (_, _) => @mode.Mode::stateless("idl", token_base))
  @mode.define_mime("text/x-idl", @mode.ModeSpec::new("idl"))
}

///|
fn init {
  register()
}
