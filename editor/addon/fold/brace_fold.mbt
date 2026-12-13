// Brace, import and include folding (the finders are @folding's).

///|
fn line_text(cm : Editor, n : Int32) -> String {
  cm.get_line(n).unwrap_or("")
}

///|
let non_space_re : @js.RegExp = @js.RegExp::new("\\S")

///|
fn init {
  register_finder("brace", portable(@folding.brace_finder), null_if_none=true)
  register_finder(
    "brace-paren",
    portable(@folding.brace_paren_finder),
    null_if_none=true,
  )
  register_finder("import", portable(@folding.import_finder), null_if_none=true)
  register_finder(
    "include",
    portable(@folding.include_finder),
    null_if_none=true,
  )
}
