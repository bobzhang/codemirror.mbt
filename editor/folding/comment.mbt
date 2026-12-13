// Block comment folding (port of addon/fold/comment-fold.js).

///|
/// Folds block comments (for modes that define them).
pub fn comment_finder(host : &FoldHost, start : Pos) -> FoldRange? {
  let mode = host.mode_at(start)
  guard (mode.block_comment_start, mode.block_comment_end)
    is (Some(start_token), Some(end_token)) &&
    start_token != "" &&
    end_token != "" else {
    return None
  }
  let line = start.line
  let lt = line_text(host, line)
  let type_at = (ch : Int32) => {
    host.token_type_at(Pos::new(line, ch)).unwrap_or("null")
  }
  let mut start_ch = 0
  let mut at = start.ch
  let mut pass = 0
  while true {
    let found = if at <= 0 {
      -1
    } else {
      last_index_of(lt, start_token, at - 1)
    }
    if found == -1 {
      if pass == 1 {
        return None
      }
      pass = 1
      at = lt.length()
      continue
    }
    if pass == 1 && found < start.ch {
      return None
    }
    if type_at(found + 1).contains("comment") &&
      (
        found == 0 ||
        js_slice(lt, found - end_token.length(), found) == end_token ||
        !type_at(found).contains("comment")
      ) {
      start_ch = found + start_token.length()
      break
    }
    at = found - 1
  }
  let mut depth = 1
  let mut end : Int32? = None
  let mut end_ch = 0
  for i = line; i <= host.doc().last_line() && end is None; i = i + 1 {
    let text = line_text(host, i)
    let mut pos = if i == line { start_ch } else { 0 }
    while true {
      let mut next_open = index_of(text, start_token, pos)
      let mut next_close = index_of(text, end_token, pos)
      if next_open < 0 {
        next_open = text.length()
      }
      if next_close < 0 {
        next_close = text.length()
      }
      pos = next_open.min(next_close)
      if pos == text.length() {
        break
      }
      if pos == next_open {
        depth += 1
      } else {
        depth -= 1
        if depth == 0 {
          end = Some(i)
          end_ch = pos
          break
        }
      }
      pos += 1
    }
  }
  match end {
    None => None
    Some(e) if line == e && end_ch == start_ch => None
    Some(e) =>
      Some({ from: Pos::new(line, start_ch), to: Pos::new(e, end_ch), })
  }
}
