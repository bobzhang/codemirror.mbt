// Diffs and chunks (part of the port of addon/merge/merge.js). Diffs come
// from the diff_match_patch library (`window.diff_match_patch`).

///|
using @core {type Editor}

///|
using @model {type TextMarker, type Line, type LineWidget}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node, type Event, type RegExp}

///|
extern "js" fn diff_const(name : String) -> Int32 = "(n) => window[n]"

///|
fn diff_insert() -> Int32 {
  diff_const("DIFF_INSERT")
}

///|
fn diff_delete() -> Int32 {
  diff_const("DIFF_DELETE")
}

///|
fn diff_equal() -> Int32 {
  diff_const("DIFF_EQUAL")
}

///|
extern "js" fn dmp_diff_main(a : String, b : String) -> JsVal =
  #|(a, b) => {
  #|  if (!window.__cmMergeDmp) window.__cmMergeDmp = new diff_match_patch();
  #|  return window.__cmMergeDmp.diff_main(a, b);
  #|}

///|
/// A diff part: its type (DIFF_EQUAL, DIFF_INSERT or DIFF_DELETE) and text.
priv struct Part {
  tp : Int32
  mut text : String
}

///|
let non_blank_re : RegExp = RegExp::new("[^ \\t]")

///|
fn get_diff(a : String, b : String, ignore_whitespace : Bool) -> Array[Part] {
  let raw = dmp_diff_main(a, b)
  let diff : Array[Part] = []
  for i in 0..<raw.length() {
    let p = raw.index(i)
    diff.push({ tp: p.index(0).as_int(), text: p.index(1).as_string(), })
  }
  // The library sometimes leaves in empty parts, which confuse the algorithm
  let mut i = 0
  while i < diff.length() {
    let part = diff[i]
    let empty = if ignore_whitespace {
      !non_blank_re.matches(part.text)
    } else {
      part.text == ""
    }
    if empty {
      ignore(diff.remove(i))
    } else if i > 0 && diff[i - 1].tp == part.tp {
      ignore(diff.remove(i))
      diff[i - 1].text += part.text
    } else {
      i += 1
    }
  }
  diff
}

///|
/// The diff as the original's JS array of `[type, text]` pairs.
fn diff_to_js(diff : Array[Part]) -> JsVal {
  @jsapi.js_array_of(
    diff.map(p => {
      @jsapi.js_array_of([JsVal::from_int(p.tp), JsVal::from_string(p.text)])
    }),
  )
}

///|
/// A changed region: lines `[orig_from, orig_to)` of the original against
/// `[edit_from, edit_to)` of the edited text.
priv struct Chunk {
  orig_from : Int32
  orig_to : Int32
  edit_from : Int32
  edit_to : Int32
}

///|
fn chunk_to_js(c : Chunk) -> JsVal {
  let o = JsVal::object()
  o.set("origFrom", JsVal::from_int(c.orig_from))
  o.set("origTo", JsVal::from_int(c.orig_to))
  o.set("editFrom", JsVal::from_int(c.edit_from))
  o.set("editTo", JsVal::from_int(c.edit_to))
  o
}

///|
/// A mutable position (the original's `Pos` objects updated in place).
priv struct MPos {
  mut line : Int32
  mut ch : Int32
}

///|
fn move_over(
  pos : MPos,
  s : String,
  copy~ : Bool = false,
  other? : MPos,
) -> MPos {
  let out = if copy { { line: pos.line, ch: pos.ch, } } else { pos }
  let mut at = 0
  while true {
    let nl = @js.str_index_of(s, "\n", at)
    if nl == -1 {
      break
    }
    out.line += 1
    match other {
      Some(o) => o.line += 1
      None => ()
    }
    at = nl + 1
  }
  out.ch = (if at != 0 { 0 } else { out.ch }) + (s.length() - at)
  match other {
    Some(o) => o.ch = (if at != 0 { 0 } else { o.ch }) + (s.length() - at)
    None => ()
  }
  out
}

///|
fn char_code_at(s : String, i : Int32) -> Int32 {
  if i < 0 || i >= s.length() {
    -1
  } else {
    s.code_unit_at(i).to_int()
  }
}

///|
fn end_of_line_clean(diff : Array[Part], i : Int32) -> Bool {
  if i == diff.length() - 1 {
    return true
  }
  let next = diff[i + 1].text
  if (next.length() == 1 && i < diff.length() - 2) ||
    char_code_at(next, 0) != 10 {
    return false
  }
  if i == diff.length() - 2 {
    return true
  }
  let next = diff[i + 2].text
  (next.length() > 1 || i == diff.length() - 3) && char_code_at(next, 0) == 10
}

///|
fn start_of_line_clean(diff : Array[Part], i : Int32) -> Bool {
  if i == 0 {
    return true
  }
  let last = diff[i - 1].text
  if char_code_at(last, last.length() - 1) != 10 {
    return false
  }
  if i == 1 {
    return true
  }
  let last = diff[i - 2].text
  char_code_at(last, last.length() - 1) == 10
}

///|
fn get_chunks(diff : Array[Part]) -> Array[Chunk] {
  let chunks = []
  if diff.length() == 0 {
    return chunks
  }
  let mut start_edit = 0
  let mut start_orig = 0
  let edit : MPos = { line: 0, ch: 0, }
  let orig : MPos = { line: 0, ch: 0, }
  for i in 0..<diff.length() {
    let part = diff[i]
    if part.tp == diff_equal() {
      let start_off = if !start_of_line_clean(diff, i) ||
        edit.line < start_edit ||
        orig.line < start_orig {
        1
      } else {
        0
      }
      let clean_from_edit = edit.line + start_off
      let clean_from_orig = orig.line + start_off
      ignore(move_over(edit, part.text, other=orig))
      let end_off = if end_of_line_clean(diff, i) { 1 } else { 0 }
      let clean_to_edit = edit.line + end_off
      let clean_to_orig = orig.line + end_off
      if clean_to_edit > clean_from_edit {
        if i != 0 {
          chunks.push({
            orig_from: start_orig,
            orig_to: clean_from_orig,
            edit_from: start_edit,
            edit_to: clean_from_edit,
          })
        }
        start_edit = clean_to_edit
        start_orig = clean_to_orig
      }
    } else {
      ignore(
        move_over(if part.tp == diff_insert() { edit } else { orig }, part.text),
      )
    }
  }
  if start_edit <= edit.line || start_orig <= orig.line {
    chunks.push({
      orig_from: start_orig,
      orig_to: orig.line + 1,
      edit_from: start_edit,
      edit_to: edit.line + 1,
    })
  }
  chunks
}

///|
priv struct Around {
  before : Int32?
  after : Int32?
}

///|
fn chunk_boundaries_around(
  chunks : Array[Chunk],
  n : Int32,
  n_in_edit : Bool,
) -> (Around, Around) {
  let mut before_e : Int32? = None
  let mut after_e : Int32? = None
  let mut before_o : Int32? = None
  let mut after_o : Int32? = None
  for chunk in chunks {
    let from_local = if n_in_edit { chunk.edit_from } else { chunk.orig_from }
    let to_local = if n_in_edit { chunk.edit_to } else { chunk.orig_to }
    if after_e is None {
      if from_local > n {
        after_e = Some(chunk.edit_from)
        after_o = Some(chunk.orig_from)
      } else if to_local > n {
        after_e = Some(chunk.edit_to)
        after_o = Some(chunk.orig_to)
      }
    }
    if to_local <= n {
      before_e = Some(chunk.edit_to)
      before_o = Some(chunk.orig_to)
    } else if from_local <= n {
      before_e = Some(chunk.edit_from)
      before_o = Some(chunk.orig_from)
    }
  }
  ({ before: before_e, after: after_e, }, { before: before_o, after: after_o, })
}

///|
fn get_matching_orig_line(edit_line : Int32, chunks : Array[Chunk]) -> Int32? {
  let mut edit_start = 0
  let mut orig_start = 0
  for chunk in chunks {
    if chunk.edit_to > edit_line && chunk.edit_from <= edit_line {
      return None
    }
    if chunk.edit_from > edit_line {
      break
    }
    edit_start = chunk.edit_to
    orig_start = chunk.orig_to
  }
  Some(orig_start + (edit_line - edit_start))
}

///|
fn find_prev_diff(
  chunks : Array[Chunk],
  start : Int32,
  is_orig : Bool,
) -> Int32? {
  for i = chunks.length() - 1; i >= 0; i = i - 1 {
    let chunk = chunks[i]
    let to = (if is_orig { chunk.orig_to } else { chunk.edit_to }) - 1
    if to < start {
      return Some(to)
    }
  }
  None
}

///|
fn find_next_diff(
  chunks : Array[Chunk],
  start : Int32,
  is_orig : Bool,
) -> Int32? {
  for chunk in chunks {
    let from = if is_orig { chunk.orig_from } else { chunk.edit_from }
    if from > start {
      return Some(from)
    }
  }
  None
}
