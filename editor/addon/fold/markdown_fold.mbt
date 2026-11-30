// Markdown header folding (port of addon/fold/markdown-fold.js).

///|
let header_type_re : @js.RegExp = @js.RegExp::new("\\bheader\\b")

///|
let hashes_re : @js.RegExp = @js.RegExp::new("^#+")

///|
let underline_re : @js.RegExp = @js.RegExp::new("^[=\\-]+\\s*$")

///|
/// Folds Markdown sections (up to the next header of the same level).
pub fn markdown_finder(cm : Editor, start : Pos) -> FoldRange? {
  let max_depth = 100
  let is_header = (line_no : Int32) => {
    match cm.get_token_type_at(Pos::new(line_no, 0)) {
      Some(t) if t != "" => header_type_re.matches(t)
      _ => false
    }
  }
  let header_level = (line_no : Int32, line : String?, next_line : String?) => {
    match line {
      Some(l) =>
        match hashes_re.match_str(l) {
          Some(m) if is_header(line_no) => return m.text().length()
          _ => ()
        }
      None => ()
    }
    match next_line {
      Some(n) if underline_re.matches(n) && is_header(line_no + 1) =>
        if @js.str_char_at(n, 0) == "=" {
          1
        } else {
          2
        }
      _ => max_depth
    }
  }
  let first_line = cm.get_line(start.line)
  let mut next_line = cm.get_line(start.line + 1)
  let level = header_level(start.line, first_line, next_line)
  if level == max_depth {
    return None
  }
  let last_line_no = cm.last_line()
  let mut end = start.line
  let mut next_next_line = cm.get_line(end + 2)
  while end < last_line_no {
    if header_level(end + 1, next_line, next_next_line) <= level {
      break
    }
    end += 1
    next_line = next_next_line
    next_next_line = cm.get_line(end + 2)
  }
  Some({
    from: Pos::new(start.line, first_line.unwrap_or("").length()),
    to: Pos::new(end, line_text(cm, end).length()),
  })
}

///|
fn init {
  register_finder("markdown", markdown_finder)
}
