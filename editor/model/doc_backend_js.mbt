// The document code's backend operations on JavaScript: line-class regexps
// (with the class used as a regexp source, as upstream does) and a
// zero-delay timer.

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
/// Run `f` soon, after the current call stack: a zero-delay timer.
fn defer_soon(f : () -> Unit) -> Unit {
  ignore(@js.set_timeout(f, 0))
}
