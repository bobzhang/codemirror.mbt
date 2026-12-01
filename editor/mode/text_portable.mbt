// Portable versions of the JavaScript string operations the mode code uses.
// Offsets are UTF-16 code units and may split a surrogate pair, as in
// JavaScript. Native and Wasm-GC use them; on JavaScript only
// text_wbtest.mbt does, to check them against the JavaScript methods.

///|
/// `String.prototype.charAt`: one code unit, or "" outside the string.
#warnings("-unused_value")
fn char_at_portable(s : String, i : Int32) -> String {
  if i >= 0 && i < s.length() {
    s.unsafe_view(start=i, end=i + 1).to_owned()
  } else {
    ""
  }
}

///|
/// `String.prototype.indexOf`: `from` is clamped to the string, and an empty
/// needle is found at the clamped offset.
#warnings("-unused_value")
fn index_of_portable(s : String, sub : String, from : Int32) -> Int32 {
  let from = from.max(0).min(s.length())
  match s.unsafe_view(start=from, end=s.length()).find(sub) {
    Some(i) => from + i
    None => -1
  }
}

///|
/// `String.prototype.slice`: a negative offset counts from the end, offsets
/// are clamped to the string, and an empty or reversed range gives "".
#warnings("-unused_value")
fn slice_portable(s : String, start : Int32, end : Int32) -> String {
  let len = s.length()
  let from = if start < 0 { (len + start).max(0) } else { start.min(len) }
  let to = if end < 0 { (len + end).max(0) } else { end.min(len) }
  if from >= to {
    ""
  } else {
    s.unsafe_view(start=from, end=to).to_owned()
  }
}

///|
/// Whether the code unit at `i` is in JavaScript's `\s` class.
#warnings("-unused_value")
fn space_at_portable(s : String, i : Int32) -> Bool {
  i >= 0 && i < s.length() && @tokenizer.is_space(s.code_unit_at(i))
}

///|
/// Whether `s` is `type/subtype` followed by `suffix`, where the type and
/// subtype are non-empty runs of ASCII letters, digits, `_` and `-`
/// (`/^[\w\-]+\/[\w\-]+\+xml$/`).
#warnings("-unused_value")
fn is_suffix_mime_portable(s : String, suffix : String) -> Bool {
  guard s.has_suffix(suffix) else { return false }
  let end = s.length() - suffix.length()
  let mut slash = -1
  for i in 0..<end {
    let c = s.code_unit_at(i)
    if c == '/' {
      guard slash < 0 else { return false }
      slash = i
    } else if !(c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-')) {
      return false
    }
  }
  slash > 0 && slash < end - 1
}

///|
/// `String.prototype.toLowerCase`: Unicode default full lowercasing,
/// including the final sigma rule.
#warnings("-unused_value")
fn lower_portable(s : String) -> String {
  @case_mapping.lowercase(s)
}
