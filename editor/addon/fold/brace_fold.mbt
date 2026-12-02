// Brace, import and include folding (port of addon/fold/brace-fold.js).

///|
priv struct Opening {
  ch : Int32
  token_type : String?
  pair : (String, String)
}

///|
fn line_text(cm : Editor, n : Int32) -> String {
  cm.get_line(n).unwrap_or("")
}

///|
let comment_or_string_re : @js.RegExp = @js.RegExp::new("^(comment|string)")

///|
/// A finder for the given bracket pairs.
pub fn bracket_folding(pairs : Array[(String, String)]) -> RangeFinder {
  (cm, start) => {
    let line = start.line
    let lt = line_text(cm, line)
    let find_opening = (pair : (String, String)) => {
      let mut at = start.ch
      let mut pass = 0
      while true {
        let found = if at <= 0 {
          -1
        } else {
          @js.str_last_index_of(lt, pair.0, at - 1)
        }
        if found == -1 {
          if pass == 1 {
            break
          }
          pass = 1
          at = lt.length()
          continue
        }
        if pass == 1 && found < start.ch {
          break
        }
        let token_type = cm.get_token_type_at(Pos::new(line, found + 1))
        if !comment_or_string_re.matches(token_type.unwrap_or("null")) {
          return Some(({ ch: found + 1, token_type, pair, } : Opening))
        }
        at = found - 1
      }
      None
    }
    let find_range = (found : Opening) => {
      let mut count = 1
      let last_line = cm.last_line()
      let mut end : Int32? = None
      let mut end_ch = 0
      let start_ch = found.ch
      for i = line; i <= last_line && end is None; i = i + 1 {
        let text = line_text(cm, i)
        let mut pos = if i == line { start_ch } else { 0 }
        while true {
          let mut next_open = @js.str_index_of(text, found.pair.0, pos)
          let mut next_close = @js.str_index_of(text, found.pair.1, pos)
          if next_open < 0 {
            next_open = text.length()
          }
          if next_close < 0 {
            next_close = text.length()
          }
          pos = if next_open < next_close { next_open } else { next_close }
          if pos == text.length() {
            break
          }
          if cm.get_token_type_at(Pos::new(i, pos + 1)) == found.token_type {
            if pos == next_open {
              count += 1
            } else {
              count -= 1
              if count == 0 {
                end = Some(i)
                end_ch = pos
                break
              }
            }
          }
          pos += 1
        }
      }
      match end {
        Some(e) if e != line =>
          Some({ from: Pos::new(line, start_ch), to: Pos::new(e, end_ch), })
        _ => None
      }
    }
    let found = []
    for pair in pairs {
      match find_opening(pair) {
        Some(o) => found.push(o)
        None => ()
      }
    }
    found.sort_by((a, b) => a.ch - b.ch)
    for f in found {
      match find_range(f) {
        Some(r) => return Some(r)
        None => ()
      }
    }
    None
  }
}

///|
let non_space_re : @js.RegExp = @js.RegExp::new("\\S")

///|
fn first_token(cm : Editor, line : Int32) -> @model.Token {
  let start = cm.get_token_at(Pos::new(line, 1))
  if !non_space_re.matches(start.string) {
    cm.get_token_at(Pos::new(line, start.end + 1))
  } else {
    start
  }
}

///|
/// Folds blocks of import statements.
pub fn import_finder(cm : Editor, start : Pos) -> FoldRange? {
  let has_import = (line : Int32) => {
    if line < cm.first_line() || line > cm.last_line() {
      return None
    }
    let tok = first_token(cm, line)
    if tok.type_ != Some("keyword") || tok.string != "import" {
      return None
    }
    // Now find closing semicolon, return its position
    let e = if cm.last_line() < line + 10 { cm.last_line() } else { line + 10 }
    for i = line; i <= e; i = i + 1 {
      let text = line_text(cm, i)
      let semi = @js.str_index_of(text, ";", 0)
      if semi != -1 {
        return Some((tok.end, Pos::new(i, semi)))
      }
    }
    None
  }
  let start_line = start.line
  guard has_import(start_line) is Some((start_ch, first_end)) else {
    return None
  }
  if has_import(start_line - 1) is Some(_) {
    return None
  }
  match has_import(start_line - 2) {
    Some((_, prev_end)) if prev_end.line == start_line - 1 => return None
    _ => ()
  }
  let mut end = first_end
  while has_import(end.line + 1) is Some((_, next_end)) {
    end = next_end
  }
  Some({ from: cm.clip_pos(Pos::new(start_line, start_ch + 1)), to: end, })
}

///|
/// Folds blocks of `#include` lines.
pub fn include_finder(cm : Editor, start : Pos) -> FoldRange? {
  let has_include = (line : Int32) => {
    if line < cm.first_line() || line > cm.last_line() {
      return None
    }
    let tok = first_token(cm, line)
    if tok.type_ == Some("meta") &&
      @js.str_slice(tok.string, 0, 8) == "#include" {
      Some(tok.start + 8)
    } else {
      None
    }
  }
  let start_line = start.line
  guard has_include(start_line) is Some(has) else { return None }
  if has_include(start_line - 1) is Some(_) {
    return None
  }
  let mut end = start_line
  while has_include(end + 1) is Some(_) {
    end += 1
  }
  Some({
    from: Pos::new(start_line, has + 1),
    to: cm.clip_pos(Pos::new(end, 1 << 30)),
  })
}

///|
fn init {
  register_finder(
    "brace",
    bracket_folding([("{", "}"), ("[", "]")]),
    null_if_none=true,
  )
  register_finder(
    "brace-paren",
    bracket_folding([("{", "}"), ("[", "]"), ("(", ")")]),
    null_if_none=true,
  )
  register_finder("import", import_finder, null_if_none=true)
  register_finder("include", include_finder, null_if_none=true)
}
