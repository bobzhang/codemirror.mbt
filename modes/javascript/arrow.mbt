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
  let fragment = stream.string
  let start = stream.start.max(0).min(fragment.length())
  guard fragment.unsafe_view(start~, end=fragment.length()).find("=>")
    is Some(offset) else {
    return
  }
  let mut arrow = start + offset
  let from = slice_index(fragment, stream.start)
  if st.conf.is_ts &&
    from <= arrow &&
    type_annotation(fragment, from, arrow) is Some(n) {
    arrow = n
  }
  let mut depth = 0
  let mut saw = false
  // The right-hand search stays bounded by the surrounding template, while
  // the backward scan can inspect the entire physical prefix.
  let line = stream.physical.data()
  let mut pos = stream.physical.start_offset() + arrow - 1
  while pos >= 0 {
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
      _ if (st.conf.word_at)(line, pos) => saw = true
      '"' | '\'' | '/' | '`' =>
        while true {
          if pos == 0 {
            return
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
    st.fat_arrow_at = Some(pos.max(0))
  }
}
