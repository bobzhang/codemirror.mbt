// Undo history.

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
  // A shared event can be replayed from a view containing only part of its
  // range. Read the inverse text from an ancestor covering the whole edit.
  let source = if change.from.line < doc.first ||
    change.to.line > doc.last_line() {
    doc.link_root()
  } else {
    doc
  }
  let hist_change : HistChange = {
    from: copy_pos(change.from),
    to: change_end(change),
    text: get_between(
      source,
      clip_pos(source, change.from),
      clip_pos(source, change.to),
    ),
    origin: None,
    full: change.full,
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
  ChangeObj::new(
    self.from,
    self.to,
    self.text,
    origin?=self.origin,
    full=self.full,
  )
}

///|
/// Pop all selection events off the end of a history array.
fn clear_selection_events(array : Array[HistEvent]) -> Unit {
  while array.length() > 0 {
    if lst(array) is Sel(_) {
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
      Some(Changes(c)) => Some(c)
      _ => None
    }
  } else if hist.done.length() > 0 && lst(hist.done) is Changes(c) {
    Some(c)
  } else if hist.done.length() > 1 &&
    hist.done[hist.done.length() - 2] is Changes(c) {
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
        Some(Sel(_)) => ()
        _ => push_selection_to_history(doc.sel, hist.done)
      }
      hist.done.push(
        Changes({
          changes: [history_change_from_change(doc, change)],
          generation: hist.generation,
        }),
      )
      while hist.done.length() > hist.undo_depth {
        hist.done.remove(0) |> ignore
        if hist.done[0] is Changes(_) {
          hist.done.remove(0) |> ignore
        }
      }
    }
  }
  hist.done.push(Sel(sel_after))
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
  prev : HistEvent?,
  sel : Selection,
) -> Bool {
  let ch = char_at(origin, 0)
  ch == "*" ||
  (
    ch == "+" &&
    (match prev {
      Some(Sel(prev)) =>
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
    hist.done[hist.done.length() - 1] = Sel(sel)
  } else {
    push_selection_to_history(sel, hist.done)
  }
  hist.last_sel_time = @js.now()
  hist.last_sel_origin = origin
  hist.last_sel_op = op_id
  if clear_redo {
    clear_selection_events(hist.undone)
  }
}

///|
fn push_selection_to_history(sel : Selection, dest : Array[HistEvent]) -> Unit {
  match dest.last() {
    Some(Sel(top)) => if !top.equals(sel) { dest.push(Sel(sel)) }
    _ => dest.push(Sel(sel))
  }
}

///|
/// Used to store marked span information in the history.
fn attach_local_spans(
  doc : Doc,
  change : HistChange,
  from : Int32,
  to : Int32,
) -> Unit {
  let mut n = imax(doc.first, from) - from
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
fn get_old_spans(
  doc : Doc,
  change : HistChange,
  from_ch : Int32,
  clip_left~ : Bool,
  clip_right~ : Bool,
) -> Array[Array[MarkedSpan]?]? {
  let found = change.spans.get(doc.id)
  if clip_left || clip_right {
    let i = if clip_left { change.text.length() - 1 } else { 0 }
    let saved = remove_cleared_spans(found.bind(lines => lines.get(i)))
    let spans = saved.map(items => items.copy()).unwrap_or([])
    // The restored line can have belonged only to the parent at the time of
    // the edit. Reuse the recipient's marker handle with the saved primary
    // span on that line. Local-only markers stay in their own document.
    let root = doc.link_root()
    if !physical_equal(root, doc) &&
      change.spans.get(root.id).bind(lines => lines.get(i)) is Some(items) {
      let present : Set[Int32] = Set([])
      for span in spans {
        if span.marker.parent is Some(shared) {
          present.insert(shared.id)
        }
      }
      for span in items {
        guard span.marker.parent is Some(shared) &&
          !shared.explicitly_cleared &&
          !present.contains(shared.id) &&
          shared.shared_markers is Some(copies) else {
          continue
        }
        guard copies.iter().find_first(m => physical_equal(m.doc, doc))
          is Some(copy) &&
          !copy.explicitly_cleared else {
          continue
        }
        spans.push({ ..span, marker: copy, })
      }
    }
    // Only this boundary line is restored in the slice. Close any span
    // whose original endpoint was on a line outside the recipient.
    let clipped = spans.map(span => {
      ..span,
      from: if clip_left && span.from is None {
        Some(0)
      } else {
        span.from
      },
      to: if clip_right && span.to is None {
        Some(from_ch + change.text[i].length())
      } else {
        span.to
      },
    })
    return Some([clear_empty_spans(clipped, None)])
  }
  guard found is Some(found) else { return None }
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
  stretched : Array[Array[MarkedSpan]?]?,
  from_ch : Int32,
  clip_left~ : Bool,
  clip_right~ : Bool,
) -> Array[Array[MarkedSpan]?]? {
  let old = get_old_spans(doc, change, from_ch, clip_left~, clip_right~)
  guard old is Some(old) else { return stretched }
  guard stretched is Some(stretched) else { return Some(old) }
  // A saved marker's endpoints may be on different lines after undo. Its
  // snapshot owns the whole restored range, including lines with no span.
  let saved : Set[Int32] = Set([])
  for line in old {
    if line is Some(spans) {
      for span in spans {
        saved.insert(span.marker.id)
      }
    }
  }
  for i in 0..<old.length().min(stretched.length()) {
    guard stretched[i] is Some(spans) else { continue }
    let extra = spans.filter(span => !saved.contains(span.marker.id))
    if !extra.is_empty() {
      old[i] = Some(
        match old[i] {
          Some(original) => original + extra
          None => extra
        },
      )
    }
  }
  Some(old)
}

///|
/// Used both to provide a copy in getHistory, and, when detaching a
/// document, to split the history in two.
fn copy_history_array(
  events : Array[HistEvent],
  new_group? : Array[Int32],
  instantiate_sel~ : Bool = false,
) -> Array[HistEvent] {
  let copy = []
  for event in events {
    match event {
      Sel(s) => copy.push(Sel(if instantiate_sel { s.deep_copy() } else { s }))
      Changes(ev) => {
        let new_changes = []
        for change in ev.changes {
          let nc : HistChange = {
            from: change.from,
            to: change.to,
            text: change.text,
            origin: None,
            full: change.full,
            spans: Map([]),
          }
          match new_group {
            Some(group) => {
              let to_remove = []
              for id, sp in change.spans {
                if group.contains(id) {
                  nc.spans[id] = sp
                  to_remove.push(id)
                }
              }
              for id in to_remove {
                change.spans.remove(id)
              }
            }
            None => ()
          }
          new_changes.push(nc)
        }
        copy.push(Changes({ changes: new_changes, generation: ev.generation, }))
      }
    }
  }
  copy
}
