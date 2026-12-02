// JavaScript implementations of the document code's backend operations. When
// the document code moves to the model, this becomes a per-backend file: the
// JS build keeps these, and other backends use the portable twins beside them.

///|
/// The match of `(^|\s)cls(?:$|\s)\s*` with `cls` taken literally:
/// the start and end offsets of the first match.
fn line_class_match_portable(classes : String, cls : String) -> (Int32, Int32)? {
  let n = classes.length()
  let len = cls.length()
  for p in 0..<=(n - len) {
    if p > 0 && !@tokenizer.is_space(classes[p - 1]) {
      continue
    }
    if js_slice(classes, p, p + len) != cls {
      continue
    }
    if p + len < n && !@tokenizer.is_space(classes[p + len]) {
      continue
    }
    let mut end = p + len
    while end < n && @tokenizer.is_space(classes[end]) {
      end += 1
    }
    return Some((if p == 0 { 0 } else { p - 1 }, end))
  }
  None
}

///|
/// Portable `line_class_has`. It treats `cls` literally, so it differs from
/// the JavaScript version only when `cls` contains regexp syntax.
#warnings("-unused_value")
fn line_class_has_portable(classes : String, cls : String) -> Bool {
  line_class_match_portable(classes, cls) is Some(_)
}

///|
/// Portable `line_class_remove`; see `line_class_has_portable`.
#warnings("-unused_value")
fn line_class_remove_portable(classes : String, cls : String) -> String? {
  guard line_class_match_portable(classes, cls) is Some((start, end)) else {
    return None
  }
  Some(
    js_slice(classes, 0, start) +
    (if start == 0 || end == classes.length() { "" } else { " " }) +
    js_slice(classes, end, classes.length()),
  )
}
