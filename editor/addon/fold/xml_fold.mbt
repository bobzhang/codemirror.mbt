// XML tag folding and tag matching (port of addon/fold/xml-fold.js).

///|
let name_start_char : String = "A-Z_a-z\\u00C0-\\u00D6\\u00D8-\\u00F6\\u00F8-\\u02FF\\u0370-\\u037D\\u037F-\\u1FFF\\u200C-\\u200D\\u2070-\\u218F\\u2C00-\\u2FEF\\u3001-\\uD7FF\\uF900-\\uFDCF\\uFDF0-\\uFFFD"

///|
let name_char : String = name_start_char +
  "-:.0-9\\u00B7\\u0300-\\u036F\\u203F-\\u2040"

///|
let xml_tag_start : @js.RegExp = @js.RegExp::new(
  "<(/?)([" + name_start_char + "][" + name_char + "]*)",
  flags="g",
)

///|
fn cmp_lc(line : Int32, ch : Int32, b : Pos) -> Int32 {
  if line != b.line {
    line - b.line
  } else {
    ch - b.ch
  }
}

///|
priv struct Iter {
  cm : Editor
  mut line : Int32
  mut ch : Int32
  mut text : String
  min : Int32
  max : Int32
}

///|
/// A line range (`to` exclusive) limiting tag scans.
pub(all) struct LineRange {
  from_line : Int32
  to_line : Int32
}

///|
fn Iter::new(cm : Editor, line : Int32, ch : Int32, range : LineRange?) -> Iter {
  {
    line,
    ch,
    cm,
    text: line_text(cm, line),
    min: match range {
      Some(r) =>
        if r.from_line > cm.first_line() {
          r.from_line
        } else {
          cm.first_line()
        }
      None => cm.first_line()
    },
    max: match range {
      Some(r) =>
        if r.to_line - 1 < cm.last_line() {
          r.to_line - 1
        } else {
          cm.last_line()
        }
      None => cm.last_line()
    },
  }
}

///|
let tag_type_re : @js.RegExp = @js.RegExp::new("\\btag\\b")

///|
fn tag_at(iter : Iter, ch : Int32) -> Bool {
  match iter.cm.get_token_type_at(Pos::new(iter.line, ch)) {
    Some(t) if t != "" => tag_type_re.matches(t)
    _ => false
  }
}

///|
fn next_line(iter : Iter) -> Bool {
  if iter.line >= iter.max {
    return false
  }
  iter.ch = 0
  iter.line += 1
  iter.text = line_text(iter.cm, iter.line)
  true
}

///|
fn prev_line(iter : Iter) -> Bool {
  if iter.line <= iter.min {
    return false
  }
  iter.line -= 1
  iter.text = line_text(iter.cm, iter.line)
  iter.ch = iter.text.length()
  true
}

///|
priv enum TagEnd {
  SelfClose
  Regular
}

///|
fn is_self_close(text : String, gt : Int32) -> Bool {
  let last_slash = @js.str_last_index_of(text, "/", gt)
  last_slash > -1 &&
  !non_space_re.matches(@js.str_slice(text, last_slash + 1, gt))
}

///|
fn to_tag_end(iter : Iter) -> TagEnd? {
  while true {
    let gt = @js.str_index_of(iter.text, ">", iter.ch)
    if gt == -1 {
      if next_line(iter) {
        continue
      } else {
        return None
      }
    }
    if !tag_at(iter, gt + 1) {
      iter.ch = gt + 1
      continue
    }
    let self_close = is_self_close(iter.text, gt)
    iter.ch = gt + 1
    return Some(if self_close { SelfClose } else { Regular })
  }
  None
}

///|
/// A tag match: whether it is a closing tag, the tag name and the length of
/// the matched `<name` text.
priv struct TagMatch {
  index : Int32
  closing : Bool
  name : String
  len : Int32
}

///|
extern "js" fn exec_from(re : @js.RegExp, s : String, i : Int32) -> JsVal =
  #|(r, s, i) => { r.lastIndex = i; return r.exec(s) }

///|
fn tag_match(m : JsVal) -> TagMatch? {
  if m.is_nullish() {
    None
  } else {
    Some({
      index: m.get("index").as_int(),
      closing: m.index(1).as_string() != "",
      name: m.index(2).as_string(),
      len: m.index(0).as_string().length(),
    })
  }
}

///|
fn to_tag_start(iter : Iter) -> TagMatch? {
  while true {
    let lt = if iter.ch != 0 {
      @js.str_last_index_of(iter.text, "<", iter.ch - 1)
    } else {
      -1
    }
    if lt == -1 {
      if prev_line(iter) {
        continue
      } else {
        return None
      }
    }
    if !tag_at(iter, lt + 1) {
      iter.ch = lt
      continue
    }
    iter.ch = lt
    match tag_match(exec_from(xml_tag_start, iter.text, lt)) {
      Some(m) if m.index == lt => return Some(m)
      _ => ()
    }
  }
  None
}

///|
fn to_next_tag(iter : Iter) -> TagMatch? {
  while true {
    match tag_match(exec_from(xml_tag_start, iter.text, iter.ch)) {
      None => if next_line(iter) { continue } else { return None }
      Some(found) => {
        if !tag_at(iter, found.index + 1) {
          iter.ch = found.index + 1
          continue
        }
        iter.ch = found.index + found.len
        return Some(found)
      }
    }
  }
  None
}

///|
fn to_prev_tag(iter : Iter) -> TagEnd? {
  while true {
    let gt = if iter.ch != 0 {
      @js.str_last_index_of(iter.text, ">", iter.ch - 1)
    } else {
      -1
    }
    if gt == -1 {
      if prev_line(iter) {
        continue
      } else {
        return None
      }
    }
    if !tag_at(iter, gt + 1) {
      iter.ch = gt
      continue
    }
    let self_close = is_self_close(iter.text, gt)
    iter.ch = gt + 1
    return Some(if self_close { SelfClose } else { Regular })
  }
  None
}

///|
/// A tag found in the document.
pub struct TagPos {
  tag : String
  from : Pos
  to : Pos
}

///|
fn find_matching_close(iter : Iter, tag : String?) -> TagPos? {
  let stack : Array[String] = []
  while true {
    let next = to_next_tag(iter)
    let start_line = iter.line
    let start_ch = iter.ch -
      (match next {
        Some(n) => n.len
        None => 0
      })
    guard next is Some(next) else { return None }
    guard to_tag_end(iter) is Some(end) else { return None }
    if end is SelfClose {
      continue
    }
    if next.closing {
      // closing tag
      let mut i = stack.length() - 1
      while i >= 0 {
        if stack[i] == next.name {
          stack.truncate(i)
          break
        }
        i -= 1
      }
      if i < 0 &&
        (match tag {
          None => true
          Some(t) => t == "" || t == next.name
        }) {
        return Some({
          tag: next.name,
          from: Pos::new(start_line, start_ch),
          to: Pos::new(iter.line, iter.ch),
        })
      }
    } else {
      // opening tag
      stack.push(next.name)
    }
  }
  None
}

///|
fn find_matching_open(iter : Iter, tag : String?) -> TagPos? {
  let stack : Array[String] = []
  while true {
    guard to_prev_tag(iter) is Some(prev) else { return None }
    if prev is SelfClose {
      ignore(to_tag_start(iter))
      continue
    }
    let end_line = iter.line
    let end_ch = iter.ch
    guard to_tag_start(iter) is Some(start) else { return None }
    if start.closing {
      // closing tag
      stack.push(start.name)
    } else {
      // opening tag
      let mut i = stack.length() - 1
      while i >= 0 {
        if stack[i] == start.name {
          stack.truncate(i)
          break
        }
        i -= 1
      }
      if i < 0 &&
        (match tag {
          None => true
          Some(t) => t == "" || t == start.name
        }) {
        return Some({
          tag: start.name,
          from: Pos::new(iter.line, iter.ch),
          to: Pos::new(end_line, end_ch),
        })
      }
    }
  }
  None
}

///|
/// Folds the content of XML elements.
pub fn xml_finder(cm : Editor, start : Pos) -> FoldRange? {
  xml_find(cm, start).0
}

///|
/// The XML fold range, and whether the original would give null (rather
/// than undefined) for no range.
fn xml_find(cm : Editor, start : Pos) -> (FoldRange?, Bool) {
  let iter = Iter::new(cm, start.line, 0, None)
  while true {
    guard to_next_tag(iter) is Some(open_tag) && iter.line == start.line else {
      return (None, false)
    }
    guard to_tag_end(iter) is Some(end) else { return (None, false) }
    if !open_tag.closing && !(end is SelfClose) {
      let start_pos = Pos::new(iter.line, iter.ch)
      return match find_matching_close(iter, Some(open_tag.name)) {
        Some(end_pos) if @selection.cmp(end_pos.from, start_pos) > 0 =>
          (Some({ from: start_pos, to: end_pos.from, }), false)
        _ => (None, true)
      }
    }
  }
  (None, false)
}

///|
/// Whether the cursor is at the opening or closing tag.
pub(all) enum TagSide {
  AtOpen
  AtClose
}

///|
/// The tags matching at a position.
pub struct TagMatchResult {
  open : TagPos?
  close : TagPos?
  at : TagSide
  /// Whether the tag at the position is self-closing.
  self_closing : Bool
}

///|
/// Find the tag at `pos` and its matching tag.
pub fn find_matching_tag(
  cm : Editor,
  pos : Pos,
  range? : LineRange,
) -> TagMatchResult? {
  let iter = Iter::new(cm, pos.line, pos.ch, range)
  if @js.str_index_of(iter.text, ">", 0) == -1 &&
    @js.str_index_of(iter.text, "<", 0) == -1 {
    return None
  }
  guard to_tag_end(iter) is Some(end) else { return None }
  let to = Pos::new(iter.line, iter.ch)
  guard to_tag_start(iter) is Some(start) else { return None }
  if cmp_lc(iter.line, iter.ch, pos) > 0 {
    return None
  }
  let here = { from: Pos::new(iter.line, iter.ch), to, tag: start.name, }
  if end is SelfClose {
    return Some({
      open: Some(here),
      close: None,
      at: AtOpen,
      self_closing: true,
    })
  }
  if start.closing {
    // closing tag
    Some({
      open: find_matching_open(iter, Some(start.name)),
      close: Some(here),
      at: AtClose,
      self_closing: false,
    })
  } else {
    // opening tag
    let iter = Iter::new(cm, to.line, to.ch, range)
    Some({
      open: Some(here),
      close: find_matching_close(iter, Some(start.name)),
      at: AtOpen,
      self_closing: false,
    })
  }
}

///|
/// Find the tags enclosing `pos` (optionally only `tag` elements).
pub fn find_enclosing_tag(
  cm : Editor,
  pos : Pos,
  range? : LineRange,
  tag? : String,
) -> (TagPos, TagPos)? {
  let iter = Iter::new(cm, pos.line, pos.ch, range)
  while true {
    guard find_matching_open(iter, tag) is Some(open) else { break }
    let forward = Iter::new(cm, pos.line, pos.ch, range)
    match find_matching_close(forward, Some(open.tag)) {
      Some(close) => return Some((open, close))
      None => ()
    }
  }
  None
}

///|
/// Find the closing tag for `name` after `pos` (up to line `end`).
pub fn scan_for_closing_tag(
  cm : Editor,
  pos : Pos,
  name : String?,
  end? : Int32,
) -> TagPos? {
  let iter = Iter::new(
    cm,
    pos.line,
    pos.ch,
    match end {
      Some(e) if e != 0 => Some({ from_line: 0, to_line: e, })
      _ => None
    },
  )
  find_matching_close(iter, name)
}
