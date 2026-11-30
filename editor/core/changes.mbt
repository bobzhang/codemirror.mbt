// UPDATING

///|
pub fn BeforeChange::cancel(self : BeforeChange) -> Unit {
  self.canceled = true
}

///|
/// Change the pending change. Only allowed for changes not coming from the
/// undo history.
pub fn BeforeChange::update(
  self : BeforeChange,
  from? : Pos,
  to? : Pos,
  text? : Array[String],
  origin? : String,
) -> Unit {
  if !self.can_update {
    return
  }
  if from is Some(f) {
    self.from = clip_pos(self.doc, f)
  }
  if to is Some(t) {
    self.to = clip_pos(self.doc, t)
  }
  if text is Some(t) {
    self.text = t
  }
  if origin is Some(_) {
    self.origin = origin
  }
}

///|
/// Allow "beforeChange" event handlers to influence a change.
fn filter_change(doc : Doc, change : ChangeObj, update : Bool) -> ChangeObj? {
  let obj : BeforeChange = {
    canceled: false,
    from: change.from,
    to: change.to,
    text: change.text,
    origin: change.origin,
    can_update: update,
    doc,
  }
  doc.emitter.signal("beforeChange", [DocArg(doc), BeforeChangeArg(obj)])
  match doc.cm {
    Some(cm) =>
      cm.emitter.signal("beforeChange", [Ed(cm), BeforeChangeArg(obj)])
    None => ()
  }
  if obj.canceled {
    match doc.cm {
      Some(cm) => cm.cur_op.unwrap().update_input = 2
      None => ()
    }
    return None
  }
  Some(ChangeObj::new(obj.from, obj.to, obj.text, origin?=obj.origin))
}

///|
fn has_before_change(doc : Doc) -> Bool {
  doc.emitter.has_handler("beforeChange") ||
  (match doc.cm {
    Some(cm) => cm.emitter.has_handler("beforeChange")
    None => false
  })
}

///|
/// Apply a change to a document, and add it to the document's history, and
/// propagate it to all linked documents.
fn make_change(
  doc : Doc,
  change : ChangeObj,
  ignore_read_only~ : Bool = false,
) -> Unit {
  match doc.cm {
    Some(cm) => {
      if cm.cur_op is None {
        return run_in_op(cm, () => make_change(doc, change, ignore_read_only~))
      }
      if cm.state.suppress_edits {
        return
      }
    }
    None => ()
  }
  let mut change = change
  if has_before_change(doc) {
    match filter_change(doc, change, true) {
      Some(c) => change = c
      None => return
    }
  }
  // Possibly split or suppress the update based on the presence of
  // read-only spans in its range.
  let split = if saw_read_only_spans.val && !ignore_read_only {
    remove_read_only_ranges(doc, change.from, change.to)
  } else {
    None
  }
  match split {
    Some(split) =>
      for i = split.length() - 1; i >= 0; i = i - 1 {
        let (from, to) = split[i]
        make_change_inner(
          doc,
          ChangeObj::new(
            from,
            to,
            if i != 0 {
              [""]
            } else {
              change.text
            },
            origin?=change.origin,
          ),
        )
      }
    None => make_change_inner(doc, change)
  }
}

///|
fn make_change_inner(doc : Doc, change : ChangeObj) -> Unit {
  if change.text.length() == 1 &&
    change.text[0] == "" &&
    cmp(change.from, change.to) == 0 {
    return
  }
  let sel_after = compute_sel_after_change(doc, change)
  add_change_to_history(
    doc,
    change,
    sel_after,
    match doc.cm {
      Some(cm) => cm.cur_op.unwrap().id
      None => -1
    },
  )
  make_change_single_doc(
    doc,
    change,
    Some(sel_after),
    stretch_spans_over_change(doc, change),
  )
  let rebased : Array[History] = []
  linked_docs(doc, (d, shared_hist) => {
    if !shared_hist && index_of_phys(rebased, d.history) == -1 {
      rebase_hist(d.history, change)
      rebased.push(d.history)
    }
    make_change_single_doc(
      d,
      change,
      None,
      stretch_spans_over_change(d, change),
    )
  })
}

///|
/// Revert a change stored in a document's history.
fn make_change_from_history(
  doc : Doc,
  type_ : String,
  allow_selection_only~ : Bool = false,
) -> Unit {
  let suppress = match doc.cm {
    Some(cm) => cm.state.suppress_edits
    None => false
  }
  if suppress && !allow_selection_only {
    return
  }
  let hist = doc.history
  let source = if type_ == "undo" { hist.done } else { hist.undone }
  let dest = if type_ == "undo" { hist.undone } else { hist.done }

  // Verify that there is a useable event (so that ctrl-z won't needlessly
  // clear selection events)
  let mut i = 0
  while i < source.length() {
    let ok = match source[i] {
      Saved(s, _, ..) => allow_selection_only && !s.equals(doc.sel)
      Edit(_) => !allow_selection_only
    }
    if ok {
      break
    }
    i += 1
  }
  if i == source.length() {
    return
  }
  hist.last_origin = None
  hist.last_sel_origin = None
  let mut event : ChangeEvent? = None
  let mut moved_selection = false
  while true {
    match source.pop() {
      Some(Saved(s, _, owner~)) => {
        push_selection_to_history(snapshot_selection(s), Snapshot, dest, owner~)
        if allow_selection_only && !s.equals(doc.sel) {
          set_selection(doc, s, clear_redo=false)
          if dest.last() is Some(Saved(last, _, ..)) && last.equals(doc.sel) {
            dest[dest.length() - 1] = Saved(doc.sel, Live, owner=Some(doc.id))
          }
          return
        }
        moved_selection = true
      }
      Some(Edit(c)) =>
        if suppress {
          source.push(Edit(c))
          return
        } else {
          event = Some(c)
          break
        }
      None => return
    }
  }
  let event = event.unwrap()

  // Build up a reverse change object to add to the opposite history stack
  // (redo when undoing, and vice versa).
  let anti_changes = []
  if !moved_selection {
    match dest.last() {
      Some(Saved(saved, _, owner~)) if owner != Some(doc.id) &&
        saved.equals(doc.sel) => freeze_pending_selection(dest)
      _ =>
        push_selection_to_history(
          snapshot_selection(doc.sel),
          Snapshot,
          dest,
          owner=Some(doc.id),
        )
    }
  }
  dest.push(Edit({ changes: anti_changes, generation: hist.generation, }))
  hist.generation = if event.generation != 0 {
    event.generation
  } else {
    hist.max_generation += 1
    hist.max_generation
  }
  let filter = has_before_change(doc)
  for i = event.changes.length() - 1; i >= 0; i = i - 1 {
    let hchange = event.changes[i]
    hchange.origin = Some(type_)
    let change = hchange.to_change()
    if filter && filter_change(doc, change, false) is None {
      source.clear()
      return
    }
    anti_changes.push(history_change_from_change(doc, change))
    make_change_single_doc(
      doc,
      change,
      if i != 0 {
        Some(compute_sel_after_change(doc, change))
      } else {
        None
      },
      merge_old_spans(doc, hchange),
      restore_from?=if i == 0 { Some(source) } else { None },
    )
    if i == 0 {
      match doc.cm {
        Some(cm) => cm.scroll_range_into_view(change.from, change_end(change))
        None => ()
      }
    }
    let rebased : Array[History] = []

    // Propagate to the linked documents
    linked_docs(doc, (d, shared_hist) => {
      if !shared_hist && index_of_phys(rebased, d.history) == -1 {
        rebase_hist(d.history, change)
        rebased.push(d.history)
      }
      // A clipped undo may leave the saved cursor in another linked document.
      let restore = i == 0 &&
        shared_hist &&
        physical_equal(d.history, hist) &&
        source.last() is Some(Saved(_, state, owner~)) &&
        !(state is Live) &&
        owner == Some(d.id)
      make_change_single_doc(
        d,
        change,
        None,
        merge_old_spans(d, hchange),
        restore_from?=if restore { Some(source) } else { None },
      )
    })
  }
}

///|
/// Sub-views need their line numbers shifted when text is added above or
/// below them in the parent document.
fn shift_doc(doc : Doc, distance : Int32) -> Unit {
  if distance == 0 {
    return
  }
  doc.first += distance
  doc.sel = Selection::new(
    doc.sel.ranges.map(range => {
      Range::new(
        Pos::new(range.anchor.line + distance, range.anchor.ch),
        Pos::new(range.head.line + distance, range.head.ch),
      )
    }),
    doc.sel.prim_index,
  )
  match doc.cm {
    Some(cm) => {
      reg_change(cm, from=doc.first, to=doc.first - distance, lendiff=distance)
      let d = cm.display
      for l in d.view_from..<d.view_to {
        reg_line_change(cm, l, "gutter")
      }
    }
    None => ()
  }
}

///|
/// More lower-level change function, handling only a single document (not
/// linked ones).
fn make_change_single_doc(
  doc : Doc,
  change : ChangeObj,
  sel_after : Selection?,
  spans : Array[Array[MarkedSpan]?]?,
  restore_from? : Array[HistoryEntry],
) -> Unit {
  match doc.cm {
    Some(cm) =>
      if cm.cur_op is None {
        return run_in_op(cm, () => {
          make_change_single_doc(doc, change, sel_after, spans, restore_from?)
        })
      }
    None => ()
  }
  defer {
    doc.update_pending_selection(doc.history.done)
    doc.update_pending_selection(doc.history.undone)
  }
  if change.to.line < doc.first {
    shift_doc(
      doc,
      change.text.length() - 1 - (change.to.line - change.from.line),
    )
    return
  }
  if change.from.line > doc.last_line() {
    return
  }
  let mut change = change
  // Clip the change to the size of this doc
  if change.from.line < doc.first {
    let shift = change.text.length() - 1 - (doc.first - change.from.line)
    shift_doc(doc, shift)
    change = ChangeObj::new(
      Pos::new(doc.first, 0),
      Pos::new(change.to.line + shift, change.to.ch),
      [lst(change.text)],
      origin?=change.origin,
    )
  }
  let last = doc.last_line()
  if change.to.line > last {
    change = ChangeObj::new(
      change.from,
      Pos::new(last, get_line(doc, last).text.length()),
      [change.text[0]],
      origin?=change.origin,
    )
  }
  change.removed = Some(get_between(doc, change.from, change.to))
  match doc.cm {
    Some(cm) => make_change_single_doc_in_editor(cm, change, spans)
    None => update_doc(doc, change, spans, None)
  }
  if restore_from is Some(stack) &&
    stack.last() is Some(Saved(saved, _, ..)) &&
    saved.ranges.all(r => {
      physical_equal(clip_pos(doc, r.anchor), r.anchor) &&
      physical_equal(clip_pos(doc, r.head), r.head)
    }) {
    set_selection_no_undo(
      doc,
      snapshot_selection(saved),
      scroll=false,
      restore_selection=true,
    )
    stack[stack.length() - 1] = Saved(doc.sel, Live, owner=Some(doc.id))
  } else {
    let mapped = match sel_after {
      Some(s) => s
      None => compute_sel_after_change(doc, change)
    }
    set_selection_no_undo(doc, mapped, scroll=false)
  }
  if doc.cant_edit &&
    skip_atomic(doc, Pos::new(doc.first_line(), 0), None, 0, false) is Some(_) {
    doc.cant_edit = false
  }
}

///|
/// Handle the interaction of a change to a document with the editor that
/// this document is part of.
fn make_change_single_doc_in_editor(
  cm : Editor,
  change : ChangeObj,
  spans : Array[Array[MarkedSpan]?]?,
) -> Unit {
  let doc = cm.doc
  let display = cm.display
  let from = change.from
  let to = change.to
  let mut recompute_max_length = false
  let mut check_width_start = from.line
  if !cm.options.line_wrapping {
    check_width_start = line_no_(visual_line(get_line(doc, from.line)))
    doc.iter_range(check_width_start, to.line + 1, line => {
      match display.max_line {
        Some(ml) =>
          if physical_equal(line, ml) {
            recompute_max_length = true
            return true
          }
        None => ()
      }
      false
    })
  }
  if doc.sel.contains(change.from, end=change.to) > -1 {
    signal_cursor_activity(cm)
  }
  update_doc(doc, change, spans, Some(estimate_height(cm)))
  if !cm.options.line_wrapping {
    doc.iter_range(check_width_start, from.line + change.text.length(), line => {
      let len = line_length(line)
      if len > display.max_line_length {
        display.max_line = Some(line)
        display.max_line_length = len
        display.max_line_changed = true
        recompute_max_length = false
      }
      false
    })
    if recompute_max_length {
      cm.cur_op.unwrap().update_max_line = true
    }
  }
  retreat_frontier(doc, from.line)
  start_worker(cm, 400)
  let lendiff = change.text.length() - (to.line - from.line) - 1
  // Remember that these lines changed, for updating the display
  if change.full {
    reg_change(cm)
  } else if from.line == to.line &&
    change.text.length() == 1 &&
    !is_whole_line_update(cm.doc, change) {
    reg_line_change(cm, from.line, "text")
  } else {
    reg_change(cm, from=from.line, to=to.line + 1, lendiff~)
  }
  let changes_handler = cm.emitter.has_handler("changes")
  let change_handler = cm.emitter.has_handler("change")
  if change_handler || changes_handler {
    let obj : ChangeObj = {
      from,
      to,
      text: change.text,
      removed: change.removed,
      origin: change.origin,
      full: false,
    }
    if change_handler {
      signal_later(cm.emitter, "change", [Ed(cm), Change(obj)])
    }
    if changes_handler {
      let op = cm.cur_op.unwrap()
      match op.change_objs {
        Some(arr) => arr.push(obj)
        None => op.change_objs = Some([obj])
      }
    }
  }
  cm.display.sel_for_context_menu = None
}

///|
fn replace_range_inner(
  doc : Doc,
  code : Array[String],
  from : Pos,
  to : Pos,
  origin : String?,
) -> Unit {
  let (from, to) = if cmp(to, from) < 0 { (to, from) } else { (from, to) }
  make_change(doc, ChangeObj::new(from, to, code, origin?))
}

// Rebasing/resetting history to deal with externally-sourced changes

///|
fn rebase_saved_position(
  pos : Pos,
  from : Int32,
  to : Int32,
  diff : Int32,
) -> Pos {
  if pos.line > from {
    if pos.line <= to {
      return Pos::new(from, 0)
    }
    if diff != 0 {
      return Pos::new(pos.line + diff, pos.ch)
    }
  }
  // Saved positions discard cursor affinity and coordinate measurements.
  if pos.sticky is Some(_) ||
    pos.outside != 0 ||
    pos.x_rel != 0.0 ||
    pos.hit_side {
    return copy_pos(pos)
  }
  pos
}

///|
fn rebase_saved_selection(
  selection : Selection,
  from : Int32,
  to : Int32,
  diff : Int32,
) -> Selection {
  // Copy the array on the first changed range. Exported history snapshots
  // have their own range objects and can keep their original coordinates.
  let mut ranges = selection.ranges
  for i, range in selection.ranges {
    let anchor = rebase_saved_position(range.anchor, from, to, diff)
    let head = rebase_saved_position(range.head, from, to, diff)
    if !physical_equal(anchor, range.anchor) ||
      !physical_equal(head, range.head) ||
      range.goal_column is Some(_) {
      if physical_equal(ranges, selection.ranges) {
        ranges = ranges.copy()
      }
      ranges[i] = Range::new(anchor, head)
    }
  }
  if physical_equal(ranges, selection.ranges) {
    selection
  } else {
    Selection::new(ranges, selection.prim_index)
  }
}

///|
/// Tries to rebase an array of history events given a change in the
/// document. If the change touches the same lines as the event, the event,
/// and everything 'behind' it, is discarded.
fn rebase_hist_array(
  array : Array[HistoryEntry],
  from : Int32,
  to : Int32,
  diff : Int32,
) -> Unit {
  let mut i = 0
  while i < array.length() {
    match array[i] {
      Saved(sub, state, owner~) => {
        if !(state is Live) && (!(state is Rebased) || from != to || diff != 0) {
          let rebased = rebase_saved_selection(sub, from, to, diff)
          if !(state is Rebased) || !physical_equal(rebased, sub) {
            array[i] = Saved(rebased, Rebased, owner~)
          }
        }
        i += 1
      }
      Edit(sub) => {
        let mut ok = true
        for cur in sub.changes {
          if to < cur.from.line {
            cur.from = Pos::new(cur.from.line + diff, cur.from.ch)
            cur.to = Pos::new(cur.to.line + diff, cur.to.ch)
          } else if from <= cur.to.line {
            ok = false
            break
          }
        }
        if !ok {
          for _ in 0..<=i {
            array.remove(0) |> ignore
          }
          // Mirrors the original loop, which continues at index 1.
          i = 1
        } else {
          i += 1
        }
      }
    }
  }
}

///|
fn rebase_hist(hist : History, change : ChangeObj) -> Unit {
  let from = change.from.line
  let to = change.to.line
  let diff = change.text.length() - (to - from) - 1
  rebase_hist_array(hist.done, from, to, diff)
  rebase_hist_array(hist.undone, from, to, diff)
}

///|
/// Utility for applying a change to a line by handle or number, returning
/// the line and optionally registering it as changed.
fn change_line(
  doc : Doc,
  handle : LineRef,
  change_type : String,
  op : (Line, Int32) -> Bool,
) -> Line? {
  let (line, no) = match handle {
    Num(n) => {
      let l = get_line(doc, clip_line(doc, n))
      (l, line_no(l))
    }
    Handle(l) => (l, line_no(l))
  }
  guard no is Some(no) else { return None }
  if op(line, no) {
    match doc.cm {
      Some(cm) => reg_line_change(cm, no, change_type)
      None => ()
    }
  }
  Some(line)
}

///|
/// A line, referred to by number or by handle.
pub(all) enum LineRef {
  Num(Int32)
  Handle(Line)
}
