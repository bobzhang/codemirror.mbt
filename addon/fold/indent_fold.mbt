// Indentation-based folding (port of addon/fold/indent-fold.js).

///|
let comment_type_re : @js.RegExp = @js.RegExp::new("\\bcomment\\b")

///|
extern "js" fn str_search(s : String, re : @js.RegExp) -> Int32 = "(s, r) => s.search(r)"

///|
fn line_indent(cm : Editor, line_no : Int32) -> Int32 {
  let text = line_text(cm, line_no)
  let space_to = str_search(text, non_space_re)
  if space_to == -1 ||
    comment_type_re.matches(
      cm.get_token_type_at(Pos::new(line_no, space_to + 1)).unwrap_or("null"),
    ) {
    return -1
  }
  @mode.count_column(text, cm.options().tab_size)
}

///|
/// Folds lines indented more than the start line.
pub fn indent_finder(cm : Editor, start : Pos) -> FoldRange? {
  let my_indent = line_indent(cm, start.line)
  if my_indent < 0 {
    return None
  }
  let mut last_line_in_fold : Int32? = None
  // Go through lines until we find a line that definitely doesn't belong
  // in the block we're folding, or to the end.
  for i = start.line + 1; i <= cm.last_line(); i = i + 1 {
    let indent = line_indent(cm, i)
    if indent == -1 {
      continue
    } else if indent > my_indent {
      // Lines with a greater indent are considered part of the block.
      last_line_in_fold = Some(i)
    } else {
      // If this line has non-space, non-comment content, and is indented
      // less or equal to the start line, it is the start of another block.
      break
    }
  }
  match last_line_in_fold {
    Some(l) if l != 0 =>
      Some({
        from: Pos::new(start.line, line_text(cm, start.line).length()),
        to: Pos::new(l, line_text(cm, l).length()),
      })
    _ => None
  }
}

///|
fn init {
  register_finder("indent", indent_finder)
}
