// Selection updates.

///|
/// If shift is held or the extend_ flag is set, extends a range to include a
/// given position (and optionally a second position). Otherwise, simply
/// returns the range between the given positions.
pub fn extend_range(
  range : Range,
  head : Pos,
  other : Pos?,
  extend_ : Bool,
) -> Range {
  if extend_ {
    let mut anchor = range.anchor
    let mut head = head
    match other {
      Some(other) => {
        let pos_before = cmp(head, anchor) < 0
        if pos_before != (cmp(other, anchor) < 0) {
          anchor = head
          head = other
        } else if pos_before != (cmp(head, other) < 0) {
          head = other
        }
      }
      None => ()
    }
    Range::new(anchor, head)
  } else {
    Range::new(other.unwrap_or(head), head)
  }
}

///|
fn doc_extend_flag(doc : Doc) -> Bool {
  match doc.cm {
    Some(cm) => cm.display.shift || doc.extending
    None => doc.extending
  }
}

///|
/// Extend the primary selection range, discard the rest.
pub fn extend_selection(
  doc : Doc,
  head : Pos,
  other? : Pos,
  extend_? : Bool,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  let extend_ = match extend_ {
    Some(e) => e
    None => doc_extend_flag(doc)
  }
  set_selection(
    doc,
    Selection::new([extend_range(doc.sel.primary(), head, other, extend_)], 0),
    scroll~,
    origin?,
  )
}

///|
/// Extend all selections (heads has one entry per selection range).
pub fn extend_selections(
  doc : Doc,
  heads : Array[Pos],
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  let extend_ = doc_extend_flag(doc)
  let out = []
  for i, r in doc.sel.ranges {
    out.push(extend_range(r, heads[i], None, extend_))
  }
  let new_sel = normalize_selection(doc.cm, out, doc.sel.prim_index)
  set_selection(doc, new_sel, scroll~, origin?, bias?)
}

///|
/// Updates a single range in the selection.
pub fn replace_one_selection(
  doc : Doc,
  i : Int32,
  range : Range,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  let ranges = doc.sel.ranges.copy()
  ranges[i] = range
  set_selection(
    doc,
    normalize_selection(doc.cm, ranges, doc.sel.prim_index),
    scroll~,
    origin?,
  )
}

///|
/// Reset the selection to a single range.
pub fn set_simple_selection(
  doc : Doc,
  anchor : Pos,
  head : Pos,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  set_selection(doc, simple_selection(anchor, head~), scroll~, origin?, bias?)
}

///|
pub fn BeforeSelectionChange::update(
  self : BeforeSelectionChange,
  ranges : Array[Range],
) -> Unit {
  self.ranges = ranges.map(r => {
    Range::new(clip_pos(self.doc, r.anchor), clip_pos(self.doc, r.head))
  })
}

///|
/// Give beforeSelectionChange handlers a chance to influence a selection
/// update.
fn filter_selection_change(
  doc : Doc,
  sel : Selection,
  origin : String?,
) -> Selection {
  let obj : BeforeSelectionChange = { ranges: sel.ranges, origin, doc, }
  doc.emitter.signal("beforeSelectionChange", [DocArg(doc), BeforeSel(obj)])
  match doc.cm {
    Some(cm) =>
      cm.emitter.signal("beforeSelectionChange", [Ed(cm), BeforeSel(obj)])
    None => ()
  }
  if !physical_equal(obj.ranges, sel.ranges) {
    normalize_selection(doc.cm, obj.ranges, obj.ranges.length() - 1)
  } else {
    sel
  }
}

///|
fn set_selection_replace_history(
  doc : Doc,
  sel : Selection,
  scroll~ : Bool = true,
  origin? : String,
) -> Unit {
  let done = doc.history.done
  match done.last() {
    Some(Sel(_)) => {
      done[done.length() - 1] = Sel(sel)
      set_selection_no_undo(doc, sel, scroll~, origin?)
    }
    _ => set_selection(doc, sel, scroll~, origin?)
  }
}

///|
/// Set a new selection.
pub fn set_selection(
  doc : Doc,
  sel : Selection,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
  clear_redo~ : Bool = true,
) -> Unit {
  set_selection_no_undo(doc, sel, scroll~, origin?, bias?)
  add_selection_to_history(
    doc,
    doc.sel,
    match doc.cm {
      Some(cm) => cm.cur_op.map(o => o.id).unwrap_or(-1)
      None => -1
    },
    origin,
    clear_redo,
  )
}

///|
/// After unlinking, an independent history can retain parent selections
/// whose lines no longer exist in this document.
fn clip_history_selection(doc : Doc, selection : Selection) -> Selection {
  if doc.linked.iter().any(link => link.shared_hist) {
    return selection
  }
  let last = doc.last_line()
  fn clip_missing_line(pos : Pos) -> Pos {
    if pos.line < doc.first || pos.line > last {
      clip_pos(doc, pos)
    } else {
      pos
    }
  }
  let mut ranges = selection.ranges
  for i, range in selection.ranges {
    let anchor = clip_missing_line(range.anchor)
    let head = clip_missing_line(range.head)
    if !physical_equal(anchor, range.anchor) ||
      !physical_equal(head, range.head) {
      if physical_equal(ranges, selection.ranges) {
        ranges = ranges.copy()
      }
      let clipped = Range::new(anchor, head)
      if range.goal_column is Some(column) {
        clipped.set_goal_column(column)
      }
      ranges[i] = clipped
    }
  }
  if physical_equal(ranges, selection.ranges) {
    selection
  } else {
    normalize_selection(doc.cm, ranges, selection.prim_index)
  }
}

///|
fn set_selection_no_undo(
  doc : Doc,
  sel : Selection,
  scroll~ : Bool = true,
  origin? : String,
  bias? : Int32,
) -> Unit {
  let mut sel = sel
  if doc.emitter.has_handler("beforeSelectionChange") ||
    (match doc.cm {
      Some(cm) => cm.emitter.has_handler("beforeSelectionChange")
      None => false
    }) {
    sel = filter_selection_change(doc, sel, origin)
  }
  let bias = match bias {
    Some(b) => b
    None =>
      if cmp(sel.primary().head, doc.sel.primary().head) < 0 {
        -1
      } else {
        1
      }
  }
  set_selection_inner(doc, skip_atomic_in_selection(doc, sel, bias, true))
  if scroll {
    match doc.cm {
      Some(cm) =>
        if cm.options.read_only != "nocursor" {
          ensure_cursor_visible(cm)
        }
      None => ()
    }
  }
}

///|
fn set_selection_inner(doc : Doc, sel : Selection) -> Unit {
  if sel.equals(doc.sel) {
    return
  }
  doc.sel = sel
  match doc.cm {
    Some(cm) => {
      let op = cm.cur_op.unwrap()
      op.update_input = 1
      op.selection_changed = true
      signal_cursor_activity(cm)
    }
    None => ()
  }
  signal_later(doc.emitter, "cursorActivity", [DocArg(doc)])
}

///|
/// Verify that the selection does not partially select any atomic marked
/// ranges.
fn re_check_selection(doc : Doc) -> Unit {
  set_selection_inner(doc, skip_atomic_in_selection(doc, doc.sel, 0, false))
}

///|
/// Return a selection that does not partially select any atomic ranges.
fn skip_atomic_in_selection(
  doc : Doc,
  sel : Selection,
  bias : Int32,
  may_clear : Bool,
) -> Selection {
  let mut out : Array[Range]? = None
  for i, range in sel.ranges {
    let old = if sel.ranges.length() == doc.sel.ranges.length() {
      Some(doc.sel.ranges[i])
    } else {
      None
    }
    let new_anchor = skip_atomic_or_start(
      doc,
      range.anchor,
      old.map(o => o.anchor),
      bias,
      may_clear,
    )
    let new_head = if physical_equal(range.head, range.anchor) {
      new_anchor
    } else {
      skip_atomic_or_start(
        doc,
        range.head,
        old.map(o => o.head),
        bias,
        may_clear,
      )
    }
    if out is Some(_) ||
      !physical_equal(new_anchor, range.anchor) ||
      !physical_equal(new_head, range.head) {
      let o = match out {
        Some(o) => o
        None => {
          let o = sel.ranges[0:i].to_owned()
          out = Some(o)
          o
        }
      }
      o.push(Range::new(new_anchor, new_head))
    }
  }
  match out {
    Some(o) => normalize_selection(doc.cm, o, sel.prim_index)
    None => sel
  }
}

///|
fn skip_atomic_inner(
  doc : Doc,
  pos : Pos,
  old_pos : Pos?,
  dir : Int32,
  may_clear : Bool,
) -> Pos? {
  let line = get_line(doc, pos.line)
  let mut i = 0
  while line.marked_spans is Some(spans) && i < spans.length() {
    let sp = spans[i]
    let m = sp.marker
    // Determine if we should prevent the cursor being placed to the
    // left/right of an atomic marker.
    let prevent_cursor_left = match m.opts.select_left {
      Some(b) => !b
      None => m.opts.inclusive_left
    }
    let prevent_cursor_right = match m.opts.select_right {
      Some(b) => !b
      None => m.opts.inclusive_right
    }
    if (match sp.from {
        None => true
        Some(f) => if prevent_cursor_left { f <= pos.ch } else { f < pos.ch }
      }) &&
      (match sp.to {
        None => true
        Some(t) => if prevent_cursor_right { t >= pos.ch } else { t > pos.ch }
      }) {
      if may_clear {
        m.emitter.signal("beforeCursorEnter", [])
        if m.explicitly_cleared {
          if line.marked_spans is None {
            break
          } else {
            continue
          }
        }
      }
      if !m.opts.is_atomic {
        i += 1
        continue
      }
      match old_pos {
        Some(old_pos) => {
          let mut near = m.find_side(if dir < 0 { 1 } else { -1 })
          if (if dir < 0 { prevent_cursor_right } else { prevent_cursor_left }) {
            near = match near {
              Some(n) =>
                move_pos(
                  doc,
                  n,
                  -dir,
                  if n.line == pos.line {
                    Some(line)
                  } else {
                    None
                  },
                )
              None => None
            }
          }
          match near {
            Some(near) =>
              if near.line == pos.line {
                let diff = cmp(near, old_pos)
                if diff != 0 && (if dir < 0 { diff < 0 } else { diff > 0 }) {
                  return skip_atomic_inner(doc, near, Some(pos), dir, may_clear)
                }
              }
            None => ()
          }
        }
        None => ()
      }
      let mut far = m.find_side(if dir < 0 { -1 } else { 1 })
      if (if dir < 0 { prevent_cursor_left } else { prevent_cursor_right }) {
        far = match far {
          Some(f) =>
            move_pos(
              doc,
              f,
              dir,
              if f.line == pos.line {
                Some(line)
              } else {
                None
              },
            )
          None => None
        }
      }
      return match far {
        Some(far) => skip_atomic_inner(doc, far, Some(pos), dir, may_clear)
        None => None
      }
    }
    i += 1
  }
  Some(pos)
}

///|
/// Ensure a given position is not inside an atomic range.
fn skip_atomic(
  doc : Doc,
  pos : Pos,
  old_pos : Pos?,
  bias : Int32,
  may_clear : Bool,
) -> Pos? {
  let dir = if bias == 0 { 1 } else { bias }
  match skip_atomic_inner(doc, pos, old_pos, dir, may_clear) {
    Some(p) => Some(p)
    None => {
      let r = if !may_clear {
        skip_atomic_inner(doc, pos, old_pos, dir, true)
      } else {
        None
      }
      match r {
        Some(p) => Some(p)
        None =>
          match skip_atomic_inner(doc, pos, old_pos, -dir, may_clear) {
            Some(p) => Some(p)
            None =>
              if !may_clear {
                skip_atomic_inner(doc, pos, old_pos, -dir, true)
              } else {
                None
              }
          }
      }
    }
  }
}

///|
fn skip_atomic_or_start(
  doc : Doc,
  pos : Pos,
  old_pos : Pos?,
  bias : Int32,
  may_clear : Bool,
) -> Pos {
  match skip_atomic(doc, pos, old_pos, bias, may_clear) {
    Some(p) => p
    None => {
      doc.cant_edit = true
      Pos::new(doc.first, 0)
    }
  }
}

///|
fn move_pos(doc : Doc, pos : Pos, dir : Int32, line : Line?) -> Pos? {
  if dir < 0 && pos.ch == 0 {
    if pos.line > doc.first {
      Some(line_end_pos(doc, pos.line - 1))
    } else {
      None
    }
  } else if dir > 0 &&
    pos.ch ==
    (match line {
      Some(l) => l
      None => get_line(doc, pos.line)
    }).text.length() {
    if pos.line < doc.first + doc.size() - 1 {
      Some(Pos::new(pos.line + 1, 0))
    } else {
      None
    }
  } else {
    Some(Pos::new(pos.line, pos.ch + dir))
  }
}

///|
pub fn select_all(cm : Editor) -> Unit {
  cm.set_selection(
    Pos::new(cm.doc.first_line(), 0),
    head=line_end_pos(cm.doc, cm.doc.last_line()),
    scroll=false,
  )
}
