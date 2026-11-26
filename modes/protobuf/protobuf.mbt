// Protocol Buffers mode (port of mode/protobuf/protobuf.js).

///|
using @js {type RegExp}

///|
let keyword_array : Array[String] = [
  "package", "message", "import", "syntax", "required", "optional", "repeated", "reserved",
  "default", "extensions", "packed", "bool", "bytes", "double", "enum", "float",
  "string", "int32", "int64", "uint32", "uint64", "sint32", "sint64", "fixed32",
  "fixed64", "sfixed32", "sfixed64", "option", "service", "rpc", "returns",
]

///|
let keywords : RegExp = RegExp::new(
  "^((" + keyword_array.join(")|(") + "))\\b",
  flags="i",
)

///|
let identifiers : RegExp = RegExp::new(
  "^[_A-Za-z\\xa1-\\uffff][_A-Za-z0-9\\xa1-\\uffff]*",
)

///|
let number_start_re : RegExp = RegExp::new("^[0-9\\.+-]")

///|
let hex_re : RegExp = RegExp::new("^[+-]?0x[0-9a-fA-F]+")

///|
let float_re : RegExp = RegExp::new("^[+-]?\\d*\\.\\d+([EeDd][+-]?\\d+)?")

///|
let int_re : RegExp = RegExp::new("^[+-]?\\d+([EeDd][+-]?\\d+)?")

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
  if stream.match_str("//") {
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
  // Handle Strings
  if stream.matches(dq_re) || stream.matches(sq_re) {
    return Some("string")
  }
  // Handle words
  if stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  None
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in keyword_array {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "protobuf", hint)
  @mode.define_mode("protobuf", (_, _) => {
    let m = @mode.Mode::stateless("protobuf", token_base)
    m.props["fold"] = Json::string("brace")
    m
  })
  @mode.define_mime("text/x-protobuf", @mode.ModeSpec::new("protobuf"))
}

///|
fn init {
  register()
}
