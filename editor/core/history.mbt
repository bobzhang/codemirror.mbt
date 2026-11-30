// Undo history.

///|
fn HistoryEntry::to_event(self : HistoryEntry) -> HistEvent {
  match self {
    Saved(s, _, ..) => Sel(s)
    Edit(c) => Changes(c)
  }
}

///|
fn HistoryEntry::from_event(event : HistEvent) -> HistoryEntry {
  match event {
    Sel(s) => Saved(s, Snapshot, owner=None)
    Changes(c) => Edit(c)
  }
}

///|
fn History::new(prev : History?) -> History {
  {
    done: [],
    undone: [],
    undo_depth: match prev {
      Some(p) => p.undo_depth
      None => 1 << 30
    },
    last_mod_time: 0.0,
    last_sel_time: 0.0,
    last_op: -1,
    last_sel_op: -1,
    last_origin: None,
    last_sel_origin: None,
    generation: match prev {
      Some(p) => p.max_generation
      None => 1
    },
    max_generation: match prev {
      Some(p) => p.max_generation
      None => 1
    },
  }
}

///|
/// Create a history change event from an updateDoc-style change object.
fn history_change_from_change(doc : Doc, change : ChangeObj) -> HistChange {
  let hist_change : HistChange = {
    from: copy_pos(change.from),
    to: change_end(change),
    text: get_between(doc, change.from, change.to),
    origin: None,
    spans: Map([]),
  }
  attach_local_spans(doc, hist_change, change.from.line, change.to.line + 1)
  linked_docs(
    doc,
    (d, _) => {
      attach_local_spans(d, hist_change, change.from.line, change.to.line + 1)
    },
    shared_hist_only=true,
  )
  hist_change
}

///|
fn HistChange::to_change(self : HistChange) -> ChangeObj {
  ChangeObj::new(self.from, self.to, self.text, origin?=self.origin)
}

///|
/// Pop all selection events off the end of a history array.
fn clear_selection_events(array : Array[HistoryEntry]) -> Unit {
  while array.length() > 0 {
    if lst(array) is Saved(_, _, ..) {
      array.pop() |> ignore
    } else {
      break
    }
  }
}

///|
/// Find the top change event in the history. Pop off selection events that
/// are in the way.
fn last_change_event(hist : History, force : Bool) -> ChangeEvent? {
  if force {
    clear_selection_events(hist.done)
    match hist.done.last() {
      Some(Edit(c)) => Some(c)
      _ => None
    }
  } else if hist.done.length() > 0 && lst(hist.done) is Edit(c) {
    Some(c)
  } else if hist.done.length() > 1 &&
    hist.done[hist.done.length() - 2] is Edit(c) {
    hist.done.pop() |> ignore
    Some(c)
  } else {
    None
  }
}

///|
fn history_event_delay(doc : Doc) -> Double {
  match doc.cm {
    Some(cm) => cm.options.history_event_delay.to_double()
    None => 500.0
  }
}

///|
/// Register a change in the history. Merges changes that are within a
/// single operation, or are close together with an origin that allows
/// merging (starting with "+") into a single event.
fn add_change_to_history(
  doc : Doc,
  change : ChangeObj,
  sel_after : Selection,
  op_id : Int32,
) -> Unit {
  let hist = doc.history
  hist.undone.clear()
  let time = @js.now()
  let mut merged = false
  let same_op = op_id != -1 && hist.last_op == op_id
  let can_merge = same_op ||
    (match (hist.last_origin, change.origin) {
      (Some(lo), Some(o)) =>
        lo == o &&
        (
          (
            char_at(o, 0) == "+" &&
            hist.last_mod_time > time - history_event_delay(doc)
          ) ||
          char_at(o, 0) == "*"
        )
      _ => false
    })
  let cur = if can_merge { last_change_event(hist, same_op) } else { None }
  match cur {
    Some(cur) => {
      // Merge this change into the last event
      let last = lst(cur.changes)
      merged = true
      if cmp(change.from, change.to) == 0 && cmp(change.from, last.to) == 0 {
        // Optimized case for simple insertion -- don't want to add new
        // changesets for every character typed
        last.to = change_end(change)
      } else {
        // Add new sub-event
        cur.changes.push(history_change_from_change(doc, change))
      }
    }
    None => {
      // Can not be merged, start a new event.
      match hist.done.last() {
        Some(Saved(_, _, ..)) => ()
        _ => hist.done.push(Saved(doc.sel, Live, owner=Some(doc.id)))
      }
      freeze_pending_selection(hist.done)
      hist.done.push(
        Edit({
          changes: [history_change_from_change(doc, change)],
          generation: hist.generation,
        }),
      )
      while hist.done.length() > hist.undo_depth {
        hist.done.remove(0) |> ignore
        if hist.done[0] is Edit(_) {
          hist.done.remove(0) |> ignore
        }
      }
    }
  }
  hist.done.push(Saved(sel_after, Live, owner=Some(doc.id)))
  hist.max_generation += 1
  hist.generation = hist.max_generation
  hist.last_mod_time = time
  hist.last_sel_time = time
  hist.last_op = op_id
  hist.last_sel_op = op_id
  hist.last_origin = change.origin
  hist.last_sel_origin = change.origin
  if !merged {
    doc.emitter.signal("historyAdded", [])
  }
}

///|
fn selection_event_can_be_merged(
  doc : Doc,
  origin : String,
  prev : HistoryEntry?,
  sel : Selection,
) -> Bool {
  let ch = char_at(origin, 0)
  ch == "*" ||
  (
    ch == "+" &&
    (match prev {
      Some(Saved(prev, _, ..)) =>
        prev.ranges.length() == sel.ranges.length() &&
        prev.something_selected() == sel.something_selected() &&
        @js.now() - doc.history.last_sel_time <= history_event_delay(doc)
      _ => false
    })
  )
}

///|
/// Called whenever the selection changes, sets the new selection as the
/// pending selection in the history, and pushes the old pending selection
/// into the 'done' array when it was significantly different.
fn add_selection_to_history(
  doc : Doc,
  sel : Selection,
  op_id : Int32,
  origin : String?,
  clear_redo : Bool,
) -> Unit {
  let hist = doc.history
  freeze_pending_selection(hist.undone)
  let merge = (op_id != -1 && op_id == hist.last_sel_op) ||
    (match (origin, hist.last_sel_origin) {
      (Some(o), Some(lo)) =>
        lo == o &&
        (
          (
            hist.last_mod_time == hist.last_sel_time &&
            hist.last_origin == Some(o)
          ) ||
          selection_event_can_be_merged(doc, o, hist.done.last(), sel)
        )
      _ => false
    })
  if merge && hist.done.length() > 0 {
    hist.done[hist.done.length() - 1] = Saved(sel, Live, owner=Some(doc.id))
  } else {
    push_selection_to_history(sel, Live, hist.done, owner=Some(doc.id))
  }
  hist.last_sel_time = @js.now()
  hist.last_sel_origin = origin
  hist.last_sel_op = op_id
  if clear_redo {
    clear_selection_events(hist.undone)
  }
}

///|
/// Detach the range array, vertical goals and endpoints with cached JS wrappers.
fn snapshot_selection(sel : Selection) -> Selection {
  Selection::new(sel.ranges.map(r => r.copy()), sel.prim_index)
}

///|
fn same_saved_selection(a : Selection, b : Selection) -> Bool {
  guard a.equals(b) else { return false }
  fn same_measurement(p : Pos, q : Pos) {
    p.x_rel == q.x_rel && p.outside == q.outside && p.hit_side == q.hit_side
  }
  for i, r in a.ranges {
    let other = b.ranges[i]
    if r.goal_column != other.goal_column ||
      !same_measurement(r.anchor, other.anchor) ||
      !same_measurement(r.head, other.head) {
      return false
    }
  }
  true
}

///|
/// Only a trailing selection can follow a live range. Capture that exact
/// selection before appending another event.
fn freeze_pending_selection(stack : Array[HistoryEntry]) -> Unit {
  if stack.last() is Some(Saved(sel, Live, owner~)) {
    stack[stack.length() - 1] = Saved(snapshot_selection(sel), Snapshot, owner~)
  }
}

///|
fn Doc::update_pending_selection(
  self : Doc,
  stack : Array[HistoryEntry],
) -> Unit {
  if stack.last() is Some(Saved(last, Live, owner~)) &&
    owner == Some(self.id) &&
    !physical_equal(last, self.sel) {
    stack[stack.length() - 1] = Saved(self.sel, Live, owner~)
  }
}

///|
fn Doc::release_pending_selection(self : Doc) -> Unit {
  fn release(stack : Array[HistoryEntry]) {
    if stack.last() is Some(Saved(_, Live, owner~)) && owner == Some(self.id) {
      freeze_pending_selection(stack)
    }
  }
  release(self.history.done)
  release(self.history.undone)
}

///|
fn push_selection_to_history(
  sel : Selection,
  state : SavedState,
  dest : Array[HistoryEntry],
  owner~ : Int32?,
) -> Unit {
  if dest.last() is Some(Saved(top, _, ..)) && top.equals(sel) {
    // Coalesce the coordinates while retaining the newest cursor state.
    dest[dest.length() - 1] = Saved(sel, state, owner~)
    return
  }
  freeze_pending_selection(dest)
  dest.push(Saved(sel, state, owner~))
}

///|
/// Used to store marked span information in the history.
fn attach_local_spans(
  doc : Doc,
  change : HistChange,
  from : Int32,
  to : Int32,
) -> Unit {
  let mut n = 0
  doc.iter_range(imax(doc.first, from), imin(doc.first + doc.size(), to), line => {
    match line.marked_spans {
      Some(spans) => {
        let existing = match change.spans.get(doc.id) {
          Some(e) => e
          None => {
            let e = Map([])
            change.spans[doc.id] = e
            e
          }
        }
        existing[n] = spans
      }
      None => ()
    }
    n += 1
    false
  })
}

///|
/// When un/re-doing restores text containing marked spans, those that have
/// been explicitly cleared should not be restored.
fn remove_cleared_spans(spans : Array[MarkedSpan]?) -> Array[MarkedSpan]? {
  guard spans is Some(spans) else { return None }
  let out = spans.filter(s => !s.marker.explicitly_cleared)
  if out.length() == spans.length() {
    Some(spans)
  } else if out.length() > 0 {
    Some(out)
  } else {
    None
  }
}

///|
/// Retrieve and filter the old marked spans stored in a change event.
fn get_old_spans(doc : Doc, change : HistChange) -> Array[Array[MarkedSpan]?]? {
  guard change.spans.get(doc.id) is Some(found) else { return None }
  let nw = []
  for i in 0..<change.text.length() {
    nw.push(remove_cleared_spans(found.get(i)))
  }
  Some(nw)
}

///|
/// Used for un/re-doing changes from the history. Combines the result of
/// computing the existing spans with the set of spans that existed in the
/// history.
fn merge_old_spans(
  doc : Doc,
  change : HistChange,
) -> Array[Array[MarkedSpan]?]? {
  let old = get_old_spans(doc, change)
  let stretched = stretch_spans_over_change(doc, change.to_change())
  guard old is Some(old) else { return stretched }
  guard stretched is Some(stretched) else { return Some(old) }
  for i in 0..<old.length() {
    let old_cur = old[i]
    let stretch_cur = if i < stretched.length() { stretched[i] } else { None }
    match (old_cur, stretch_cur) {
      (Some(oc), Some(sc)) => {
        let oc = oc.copy()
        for span in sc {
          let mut found = false
          for o in oc {
            if physical_equal(o.marker, span.marker) {
              found = true
              break
            }
          }
          if !found {
            oc.push(span)
          }
        }
        old[i] = Some(oc)
      }
      (None, Some(_)) => old[i] = stretch_cur
      _ => ()
    }
  }
  Some(old)
}

///|
/// Copy the externally visible history without sharing mutable selections or text.
fn copy_history_array(events : Array[HistEvent]) -> Array[HistEvent] {
  events.map(event => {
    match event {
      Sel(s) => Sel(snapshot_selection(s))
      Changes(ev) => Changes(copy_change_event(ev))
    }
  })
}

///|
fn copy_change_event(
  event : ChangeEvent,
  new_group? : Array[Int32],
) -> ChangeEvent {
  let changes = event.changes.map(change => {
    let spans = Map([])
    if new_group is Some(group) {
      for id in group {
        if change.spans.get(id) is Some(marked) {
          spans[id] = marked
          change.spans.remove(id)
        }
      }
    }
    { ..change, text: change.text.copy(), origin: None, spans, }
  })
  { ..event, changes, }
}

///|
fn split_history_entries(
  entries : Array[HistoryEntry],
  group : Array[Int32],
) -> Array[HistoryEntry] {
  entries.mapi((i, entry) => {
    match entry {
      Edit(ev) => Edit(copy_change_event(ev, new_group=group))
      Saved(sel, state, owner~) => {
        let copy = snapshot_selection(sel)
        if state is Live && owner is Some(id) && group.contains(id) {
          entries[i] = Saved(copy, Snapshot, owner~)
          entry
        } else {
          Saved(copy, if state is Live { Snapshot } else { state }, owner~)
        }
      }
    }
  })
}
