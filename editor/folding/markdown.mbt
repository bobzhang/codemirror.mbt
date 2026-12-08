// Markdown header folding (port of addon/fold/markdown-fold.js).

///|
/// Folds Markdown sections (up to the next header of the same level).
pub fn markdown_finder(host : &FoldHost, start : Pos) -> FoldRange? {
  let doc = host.doc()
  let max_depth = 100
  let is_header = (line_no : Int32) => {
    match host.token_type_at(Pos::new(line_no, 0)) {
      Some(t) if t != "" => has_word(t, "header")
      _ => false
    }
  }
  // /^#+/: the number of leading hashes.
  let hashes = (s : String) => {
    let mut n = 0
    while n < s.length() && s.code_unit_at(n) == '#' {
      n += 1
    }
    n
  }
  // /^[=\-]+\s*$/
  let underline = (s : String) => {
    let mut i = 0
    while i < s.length() &&
          (s.code_unit_at(i) == '=' || s.code_unit_at(i) == '-') {
      i += 1
    }
    if i == 0 {
      return false
    }
    for j in i..<s.length() {
      if !is_js_space(s.code_unit_at(j)) {
        return false
      }
    }
    true
  }
  let header_level = (line_no : Int32, line : String?, next_line : String?) => {
    match line {
      Some(l) if hashes(l) > 0 && is_header(line_no) => return hashes(l)
      _ => ()
    }
    match next_line {
      Some(n) if underline(n) && is_header(line_no + 1) =>
        if n.code_unit_at(0) == '=' {
          1
        } else {
          2
        }
      _ => max_depth
    }
  }
  let first_line = doc.get_line(start.line)
  let mut next_line = doc.get_line(start.line + 1)
  let level = header_level(start.line, first_line, next_line)
  if level == max_depth {
    return None
  }
  let last_line_no = doc.last_line()
  let mut end = start.line
  let mut next_next_line = doc.get_line(end + 2)
  while end < last_line_no {
    if header_level(end + 1, next_line, next_next_line) <= level {
      break
    }
    end += 1
    next_line = next_next_line
    next_next_line = doc.get_line(end + 2)
  }
  Some({
    from: Pos::new(start.line, first_line.unwrap_or("").length()),
    to: Pos::new(end, line_text(host, end).length()),
  })
}
