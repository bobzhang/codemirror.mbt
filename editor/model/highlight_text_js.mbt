// Token-type text operations on JavaScript, with upstream's regexps.

///|
let line_class_re : @js.RegExp = @js.RegExp::new(
  "(?:^|\\s+)line-(background-)?(\\S+)",
)

///|
/// The first `line-…` or `line-background-…` class in a token type: the
/// matched range (with the whitespace before it), whether it is a background
/// class, and the class name.
fn next_line_class(ty : String) -> (Int32, Int32, Bool, String)? {
  guard line_class_re.exec(ty) is Some(m) else { return None }
  Some(
    (
      m.index,
      m.index + m.text().length(),
      m.group(1) is Some(_),
      m.group(2).unwrap_or(""),
    ),
  )
}

///|
/// Whether the space-separated `classes` contain `cls`, used as regexp source
/// as upstream does (`(?:^|\s)cls(?:$|\s)`).
fn has_line_class(classes : String, cls : String) -> Bool {
  @js.RegExp::new("(?:^|\\s)" + cls + "(?:$|\\s)").matches(classes)
}

///|
let overlay_suffix_re : @js.RegExp = @js.RegExp::new("( |^)overlay .*")

///|
/// A base token type without the overlay styles appended to it.
fn strip_overlay_suffix(ty : String) -> String {
  overlay_suffix_re.replace(ty, "")
}
