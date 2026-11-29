///|
fn skip_ws_back(line : String, start : Int32, end : Int32) -> Int32 {
  let mut i = end
  while i > start && @tokenizer.is_space(line[i - 1]) {
    i -= 1
  }
  i
}

///|
fn annotation_before(
  line : String,
  start : Int32,
  end : Int32,
  word~ : Bool,
) -> Int32? {
  let mut i = end
  if word {
    while i > start && @lexer.ascii_word(line[i - 1]) {
      i -= 1
    }
    if i == end {
      return None
    }
  }
  i = skip_ws_back(line, start, i)
  if i > start && line[i - 1] == ':' {
    Some(i - 1 - start)
  } else {
    None
  }
}

///|
/// The TypeScript lookahead reports the match index relative to the substring
/// starting at the editor token start, as in the pinned mode.
fn type_annotation(line : String, start : Int32, arrow : Int32) -> Int32? {
  let end = skip_ws_back(line, start, arrow)
  if end <= start {
    return None
  }
  let last = line[end - 1]
  if last == '>' || last == '}' {
    let open : UInt16 = if last == '>' { '<' } else { '{' }
    let mut earliest = None
    let mut i = end - 1
    while i > start {
      i -= 1
      if line[i] == last {
        break
      }
      if line[i] == open &&
        annotation_before(line, start, i, word=last == '>') is Some(rhs) {
        earliest = Some(rhs)
      }
    }
    return earliest
  }
  let word_end = if end - start >= 2 && line[end - 2] == '[' && last == ']' {
    end - 2
  } else {
    end
  }
  annotation_before(line, start, word_end, word=true)
}

///|
fn find_fat_arrow(stream : Cursor, st : State) -> Unit {
  st.fat_arrow_at = None
  // Work in physical UTF-16 coordinates throughout. An enclosing template
  // can clip the right edge while leaving the full prefix visible to lookbehind.
  let physical = stream.physical
  let line = physical.data()
  let limit = physical.start_offset() + physical.length()
  let raw = physical.start_offset() + stream.start
  let start = raw.max(0).min(limit)
  guard line.unsafe_view(start~, end=limit).find("=>") is Some(offset) else {
    return
  }
  let mut arrow = start + offset
  let from = if raw < 0 { (limit + raw).max(0) } else { start }
  if st.conf.is_ts &&
    from <= arrow &&
    type_annotation(line, from, arrow) is Some(relative) {
    // CodeMirror assigns RegExp.exec(slice(start, arrow)).index directly.
    // That substring-relative index becomes the absolute search position.
    arrow = relative
  }
  let floor = physical.start_offset().min(raw).max(0)
  st.fat_arrow_at = scan_arrow(line, arrow, st.conf.word_at, floor)
}

///|
priv enum Arrow {
  At(Int32)
  // An embedding may resume at an earlier column, even on a later line that
  // starts in the outer template. Resolve the original prefix only on demand.
  Earlier(Int32, String, Int32)
}

///|
fn State::arrow_at(self : State, at : Int32) -> Bool {
  match self.fat_arrow_at {
    Some(Earlier(floor, line, arrow)) if at < floor => {
      self.fat_arrow_at = scan_arrow(line, arrow, self.conf.word_at, 0)
      self.fat_arrow_at is Some(At(pos)) && pos == at
    }
    Some(At(pos)) => pos == at
    _ => false
  }
}

///|
fn scan_arrow(
  line : String,
  arrow : Int32,
  word_at : (String, Int32) -> Bool,
  floor : Int32,
) -> Arrow? {
  // A separator just before the fragment can bind its first token. Resolve
  // nearby earlier candidates immediately, with bounded work per sibling.
  let cutoff = (floor - 32).max(0)
  let mut depth = 0
  let mut saw = false
  let mut pos = arrow - 1
  while pos >= 0 {
    if pos < cutoff {
      return Some(Earlier(floor, line, arrow))
    }
    let ch = line[pos]
    match ch {
      '(' | '[' | '{' => {
        if depth == 0 {
          pos += 1
          break
        }
        depth -= 1
        if depth == 0 {
          if ch == '(' {
            saw = true
          }
          break
        }
      }
      ')' | ']' | '}' => depth += 1
      _ if word_at(line, pos) => saw = true
      '"' | '\'' | '/' | '`' =>
        while true {
          if pos == 0 {
            return None
          }
          if pos <= cutoff {
            return Some(Earlier(floor, line, arrow))
          }
          let before = line[pos - 1]
          if before == ch && line.get(pos - 2) != Some('\\') {
            pos -= 1
            break
          }
          pos -= 1
        }
      _ if saw && depth == 0 => {
        pos += 1
        break
      }
      _ => ()
    }
    pos -= 1
  }
  if saw && depth == 0 {
    Some(At(pos.max(0)))
  } else {
    None
  }
}
