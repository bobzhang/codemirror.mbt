// GENERATED from mode/mathematica/mathematica.js. Do not edit.

///|
let re_base_form : @js.RegExp = @js.RegExp::new(
  "(?:(?:\\d+)(?:\\^\\^(?:\\.\\w+|\\w+\\.\\w*|\\w+)(?:`(?:`?(?:\\.\\d+|\\d+\\.\\d*|\\d+))?)?(?:\\*\\^[+-]?\\d+)?))",
)

///|
let re_float_form : @js.RegExp = @js.RegExp::new(
  "(?:(?:\\.\\d+|\\d+\\.\\d*|\\d+)(?:`(?:`?(?:\\.\\d+|\\d+\\.\\d*|\\d+))?)?(?:\\*\\^[+-]?\\d+)?)",
)

///|
let re_id_in_context : @js.RegExp = @js.RegExp::new(
  "(?:`?)(?:[a-zA-Z\\$][a-zA-Z0-9\\$]*)(?:`(?:[a-zA-Z\\$][a-zA-Z0-9\\$]*))*(?:`?)",
)

///|
/// The literal patterns of tokenBase, in order.
let literal_res : Array[@js.RegExp] = [
  @js.RegExp::new("(?:In|Out)\\[[0-9]*\\]"),
  @js.RegExp::new("([a-zA-Z\\$][a-zA-Z0-9\\$]*(?:`[a-zA-Z0-9\\$]+)*::usage)"),
  @js.RegExp::new(
    "([a-zA-Z\\$][a-zA-Z0-9\\$]*(?:`[a-zA-Z0-9\\$]+)*::[a-zA-Z\\$][a-zA-Z0-9\\$]*):?",
  ),
  @js.RegExp::new(
    "([a-zA-Z\\$][a-zA-Z0-9\\$]*\\s*:)(?:(?:[a-zA-Z\\$][a-zA-Z0-9\\$]*)|(?:[^:=>~@\\^\\&\\*\\)\\[\\]'\\?,\\|])).*",
  ),
  @js.RegExp::new("[a-zA-Z\\$][a-zA-Z0-9\\$]*_+[a-zA-Z\\$][a-zA-Z0-9\\$]*"),
  @js.RegExp::new("[a-zA-Z\\$][a-zA-Z0-9\\$]*_+"),
  @js.RegExp::new("_+[a-zA-Z\\$][a-zA-Z0-9\\$]*"),
  @js.RegExp::new("\\\\\\[[a-zA-Z\\$][a-zA-Z0-9\\$]*\\]"),
  @js.RegExp::new("(?:\\[|\\]|{|}|\\(|\\))"),
  @js.RegExp::new("(?:#[a-zA-Z\\$][a-zA-Z0-9\\$]*|#+[0-9]?)"),
  @js.RegExp::new(
    "(?:\\\\|\\+|\\-|\\*|\\/|,|;|\\.|:|@|~|=|>|<|&|\\||_|`|'|\\^|\\?|!|%)",
  ),
]
