// String operations for the native and Wasm-GC backends.

///|
fn str_char_at(s : String, i : Int32) -> String {
  char_at_portable(s, i)
}

///|
fn str_index_of(s : String, sub : String, from : Int32) -> Int32 {
  index_of_portable(s, sub, from)
}

///|
/// UTF-16 slice with JavaScript `String.prototype.slice` semantics.
pub fn str_slice(s : String, start : Int32, end : Int32) -> String {
  slice_portable(s, start, end)
}

///|
/// Unicode lowercasing with JavaScript `String.prototype.toLowerCase` semantics.
pub fn to_lower(s : String) -> String {
  lower_portable(s)
}

///|
fn first_non_space(s : String) -> Int32 {
  @tokenizer.whitespace_end(s, 0)
}

///|
fn space_at(s : String, i : Int32) -> Bool {
  space_at_portable(s, i)
}

///|
fn is_xml_mime(s : String) -> Bool {
  is_suffix_mime_portable(s, "+xml")
}

///|
fn is_json_mime(s : String) -> Bool {
  is_suffix_mime_portable(s, "+json")
}
