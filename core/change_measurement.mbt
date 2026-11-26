// Compute the position of the end of a change (its 'to' property refers to
// the pre-change end).

///|
pub fn change_end(change : ChangeObj) -> Pos {
  change_end_of(change.from, change.to, change.text)
}

///|
fn change_end_of(from : Pos, to : Pos, text : Array[String]) -> Pos {
  if text.length() == 0 {
    return to
  }
  Pos::new(
    from.line + text.length() - 1,
    lst(text).length() +
    (if text.length() == 1 {
      from.ch
    } else {
      0
    }),
  )
}

///|
/// Adjust a position to refer to the post-change position of the same text,
/// or the end of the change if the change covers it.
fn adjust_for_change(pos : Pos, change : ChangeObj) -> Pos {
  if cmp(pos, change.from) < 0 {
    return pos
  }
  if cmp(pos, change.to) <= 0 {
    return change_end(change)
  }
  let line = pos.line +
    change.text.length() -
    (change.to.line - change.from.line) -
    1
  let mut ch = pos.ch
  if pos.line == change.to.line {
    ch += change_end(change).ch - change.to.ch
  }
  Pos::new(line, ch)
}

///|
fn compute_sel_after_change(doc : Doc, change : ChangeObj) -> Selection {
  let out = doc.sel.ranges.map(range => Range::new(
    adjust_for_change(range.anchor, change),
    adjust_for_change(range.head, change),
  ))
  normalize_selection(doc.cm, out, doc.sel.prim_index)
}

///|
fn offset_pos(pos : Pos, old : Pos, nw : Pos) -> Pos {
  if pos.line == old.line {
    Pos::new(nw.line, pos.ch - old.ch + nw.ch)
  } else {
    Pos::new(nw.line + (pos.line - old.line), pos.ch)
  }
}

///|
/// Used by replaceSelections to allow moving the selection to the start or
/// around the replaced text. Hint may be "start" or "around".
fn compute_replaced_sel(
  doc : Doc,
  changes : Array[ChangeObj],
  hint : String,
) -> Selection {
  let out = []
  let mut old_prev = Pos::new(doc.first, 0)
  let mut new_prev = old_prev
  for i, change in changes {
    let from = offset_pos(change.from, old_prev, new_prev)
    let to = offset_pos(change_end(change), old_prev, new_prev)
    old_prev = change.to
    new_prev = to
    if hint == "around" {
      let range = doc.sel.ranges[i]
      let inv = cmp(range.head, range.anchor) < 0
      out.push(Range::new(if inv { to } else { from }, if inv {
        from
      } else {
        to
      }))
    } else {
      out.push(Range::new(from, from))
    }
  }
  Selection::new(out, doc.sel.prim_index)
}
