///|
pub fn change_end(change : ChangeObj) -> Pos {
  if change.text.is_empty() {
    return change.to
  }
  @selection.replacement_end(change.from, change.text)
}

///|
fn compute_sel_after_change(doc : Doc, change : ChangeObj) -> Selection {
  doc.sel.after_replace(
    change.from,
    change.to,
    change.text,
    allow_touching=selections_may_touch(doc.cm),
  )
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
      out.push(
        Range::new(if inv { to } else { from }, if inv { from } else { to }),
      )
    } else {
      out.push(Range::new(from, from))
    }
  }
  Selection::new(out, doc.sel.prim_index)
}
