// JavaScript implementations of the document code's backend operations. When
// the document code moves to the model, this becomes a per-backend file: the
// JS build keeps these, and other backends use the portable twins beside them.

///|
/// The regexp that finds class `cls` in a space-separated class list, as
/// `classTest` builds it upstream (the editor's own copy is `class_test`).
fn class_list_re(cls : String) -> @js.RegExp {
  @js.RegExp::new("(^|\\s)" + cls + "(?:$|\\s)\\s*")
}

///|
/// Whether the space-separated `classes` contain `cls`. Like upstream, `cls`
/// is used as a regexp source without escaping.
fn line_class_has(classes : String, cls : String) -> Bool {
  class_list_re(cls).matches(classes)
}

///|
/// Remove the first occurrence of `cls` from the space-separated `classes`,
/// with the whitespace after it. `None` when `cls` is not present; otherwise
/// the remaining classes, which may be "". Like upstream, `cls` is used as a
/// regexp source without escaping.
fn line_class_remove(classes : String, cls : String) -> String? {
  guard class_list_re(cls).exec(classes) is Some(found) else { return None }
  let end = found.index + found.text().length()
  Some(
    js_slice(classes, 0, found.index) +
    (if found.index == 0 || end == classes.length() { "" } else { " " }) +
    js_slice(classes, end, classes.length()),
  )
}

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
fn line_class_has_portable(classes : String, cls : String) -> Bool {
  line_class_match_portable(classes, cls) is Some(_)
}

///|
/// Portable `line_class_remove`; see `line_class_has_portable`.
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

///|
/// Run `f` soon, after the current call stack: a zero-delay timer.
fn defer_soon(f : () -> Unit) -> Unit {
  ignore(@js.set_timeout(f, 0))
}
