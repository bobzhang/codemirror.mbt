// Indentation-based folding (port of addon/fold/indent-fold.js).

///|
fn line_indent(source : &Source, line_no : Int32) -> Int32 {
  let text = line_text(source, line_no)
  let space_to = first_non_space(text)
  if space_to == -1 ||
    has_word(
      source.token_style(Pos::new(line_no, space_to + 1)).unwrap_or("null"),
      "comment",
    ) {
    return -1
  }
  count_column(text, source.tab_size())
}

///|
/// Folds lines indented more than the start line.
pub fn indent_finder(source : &Source, start : Pos) -> Range? {
  let my_indent = line_indent(source, start.line)
  if my_indent < 0 {
    return None
  }
  let mut last_line_in_fold : Int32? = None
  // Go through lines until we find a line that definitely doesn't belong
  // in the block we're folding, or to the end.
  for i = start.line + 1; i <= source.last_line(); i = i + 1 {
    let indent = line_indent(source, i)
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
        from: Pos::new(start.line, line_text(source, start.line).length()),
        to: Pos::new(l, line_text(source, l).length()),
      })
    _ => None
  }
}
