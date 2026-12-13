// String operations for the JavaScript backend: the host's String methods
// and regexps. Other backends use the portable versions in text_portable.mbt.

///|
using @js {str_char_at, str_index_of}

///|
/// UTF-16 slice with JavaScript `String.prototype.slice` semantics.
pub fn str_slice(s : String, start : Int32, end : Int32) -> String {
  @js.str_slice(s, start, end)
}

///|
/// Unicode lowercasing with JavaScript `String.prototype.toLowerCase` semantics.
pub fn to_lower(s : String) -> String {
  @js.to_lower(s)
}

///|
let leading_ws_re : @js.RegExp = @js.RegExp::new("[^\\s\\u00a0]")

///|
/// The offset of the first character that is not whitespace, or the length
/// of the string.
fn first_non_space(s : String) -> Int32 {
  let e = leading_ws_re.search(s)
  if e == -1 {
    s.length()
  } else {
    e
  }
}

///|
let space_re : @js.RegExp = @js.RegExp::new("[\\s\\u00a0]")

///|
/// Whether the code unit at `i` is whitespace (false outside the string).
fn space_at(s : String, i : Int32) -> Bool {
  space_re.matches(@js.str_char_at(s, i))
}

///|
let xml_mime_re : @js.RegExp = @js.RegExp::new("^[\\w\\-]+\\/[\\w\\-]+\\+xml$")

///|
let json_mime_re : @js.RegExp = @js.RegExp::new(
  "^[\\w\\-]+\\/[\\w\\-]+\\+json$",
)

///|
fn is_xml_mime(s : String) -> Bool {
  xml_mime_re.matches(s)
}

///|
fn is_json_mime(s : String) -> Bool {
  json_mime_re.matches(s)
}
