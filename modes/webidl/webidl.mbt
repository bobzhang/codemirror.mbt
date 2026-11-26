// Web IDL mode (port of mode/webidl/webidl.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^((" + words.join(")|(") + "))\\b")
}

///|
let builtin_array : Array[String] = [
  "Clamp", "Constructor", "EnforceRange", "Exposed", "ImplicitThis", "Global", "PrimaryGlobal",
  "LegacyArrayClass", "LegacyUnenumerableNamedProperties", "LenientThis", "NamedConstructor",
  "NewObject", "NoInterfaceObject", "OverrideBuiltins", "PutForwards", "Replaceable",
  "SameObject", "TreatNonObjectAsNull", "TreatNullAs", "EmptyString", "Unforgeable",
  "Unscopeable",
]

///|
let type_array : Array[String] = [
  "unsigned", "short", "long", "unrestricted", "float", "double", "boolean", "byte",
  "octet", "Promise", "ArrayBuffer", "DataView", "Int8Array", "Int16Array", "Int32Array",
  "Uint8Array", "Uint16Array", "Uint32Array", "Uint8ClampedArray", "Float32Array",
  "Float64Array", "ByteString", "DOMString", "USVString", "sequence", "object", "RegExp",
  "Error", "DOMException", "FrozenArray", "any", "void",
]

///|
let keyword_array : Array[String] = [
  "attribute", "callback", "const", "deleter", "dictionary", "enum", "getter", "implements",
  "inherit", "interface", "iterable", "legacycaller", "maplike", "partial", "required",
  "serializer", "setlike", "setter", "static", "stringifier", "typedef", "optional",
  "readonly", "or",
]

///|
let atom_array : Array[String] = ["true", "false", "Infinity", "NaN", "null"]

///|
let builtins : RegExp = word_regexp(builtin_array)

///|
let types : RegExp = word_regexp(type_array)

///|
let keywords : RegExp = word_regexp(keyword_array)

///|
let atoms : RegExp = word_regexp(atom_array)

///|
let start_defs : RegExp = word_regexp([
  "callback", "dictionary", "enum", "interface",
])

///|
let end_defs : RegExp = word_regexp(["typedef"])

///|
let single_operators : RegExp = RegExp::new("^[:<=>?]")

///|
let integers : RegExp = RegExp::new(
  "^-?([1-9][0-9]*|0[Xx][0-9A-Fa-f]+|0[0-7]*)",
)

///|
let floats : RegExp = RegExp::new(
  "^-?(([0-9]+\\.[0-9]*|[0-9]*\\.[0-9]+)([Ee][+-]?[0-9]+)?|[0-9]+[Ee][+-]?[0-9]+)",
)

///|
let identifiers : RegExp = RegExp::new("^_?[A-Za-z][0-9A-Z_a-z-]*")

///|
let identifiers_end : RegExp = RegExp::new("^_?[A-Za-z][0-9A-Z_a-z-]*(?=\\s*;)")

///|
let strings : RegExp = RegExp::new("^\"[^\"]*\"")

///|
let multiline_comments : RegExp = RegExp::new("^\\/\\*.*?\\*\\/")

///|
let multiline_comments_start : RegExp = RegExp::new("^\\/\\*.*")

///|
let multiline_comments_end : RegExp = RegExp::new("^.*?\\*\\/")

///|
let number_start_re : RegExp = RegExp::new("^-?[0-9\\.]")

///|
let next_token_re : RegExp = RegExp::new("^\\s*(.+?)\\b")

///|
priv struct IdlState {
  mut in_comment : Bool
  mut last_token : String
  mut start_def : Bool
  mut end_def : Bool
}

///|
fn read_token(stream : @mode.StringStream, state : IdlState) -> String? {
  // whitespace
  if stream.eat_space() {
    return None
  }
  // comment
  if state.in_comment {
    if stream.matches(multiline_comments_end) {
      state.in_comment = false
      return Some("comment")
    }
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.match_str("//") {
    stream.skip_to_end()
    return Some("comment")
  }
  if stream.matches(multiline_comments) {
    return Some("comment")
  }
  if stream.matches(multiline_comments_start) {
    state.in_comment = true
    return Some("comment")
  }
  // integer and float
  if stream.matches(number_start_re, consume=false) {
    if stream.matches(integers) || stream.matches(floats) {
      return Some("number")
    }
  }
  // string
  if stream.matches(strings) {
    return Some("string")
  }
  // identifier
  if state.start_def && stream.matches(identifiers) {
    return Some("def")
  }
  if state.end_def && stream.matches(identifiers_end) {
    state.end_def = false
    return Some("def")
  }
  if stream.matches(keywords) {
    return Some("keyword")
  }
  if stream.matches(types) {
    let last_token = state.last_token
    let next_token = match stream.match_re(next_token_re, consume=false) {
      Some(m) => m.group(1)
      None => None
    }
    if last_token == ":" ||
      last_token == "implements" ||
      next_token == Some("implements") ||
      next_token == Some("=") {
      // Used as identifier
      return Some("builtin")
    } else {
      // Used as type
      return Some("variable-3")
    }
  }
  if stream.matches(builtins) {
    return Some("builtin")
  }
  if stream.matches(atoms) {
    return Some("atom")
  }
  if stream.matches(identifiers) {
    return Some("variable")
  }
  // other
  if stream.matches(single_operators) {
    return Some("operator")
  }
  // unrecognized
  ignore(stream.next())
  None
}

///|
impl @mode.ModeState for IdlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for IdlState with fn token(self, stream) {
  let state = self
  let style = read_token(stream, state)
  match style {
    Some(s) if s != "" => {
      let cur = stream.current()
      state.last_token = cur
      if s == "keyword" {
        state.start_def = start_defs.matches(cur)
        state.end_def = state.end_def || end_defs.matches(cur)
      } else {
        state.start_def = false
      }
    }
    _ => ()
  }
  style
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [builtin_array, type_array, keyword_array, atom_array] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "webidl", hint)
  @mode.define_mode("webidl", (_, _) => {
    @mode.Mode::new("webidl", _ => {
      let st : IdlState = {
        in_comment: false,
        last_token: "",
        start_def: false,
        end_def: false,
      }
      st
    })
  })
  @mode.define_mime("text/x-webidl", @mode.ModeSpec::new("webidl"))
}

///|
fn init {
  register()
}
