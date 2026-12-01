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
fn history_change_from_change(
  doc : Doc,
  change : ChangeObj,
  replay? : HistChange,
) -> HistChange {
  // Linked views can disagree on the prefix of the same numbered line.
  // Store the root edit once. A linked view only needs its own inverse if
  // it loses different text or edits a different column on a shared line.
  let root = doc.link_root()
  fn inverse(view : Doc) -> ViewHistoryEdit {
    let edit = match replay {
      Some(event) => event.change_for(view, change)
      None => change
    }
    let from = clip_pos(view, edit.from)
    let to = clip_pos(view, edit.to)
    let end = if edit.text.is_empty() {
      to
    } else {
      from.after_insert(edit.text)
    }
    { from_ch: from.ch, to_ch: end.ch, text: get_between(view, from, to), }
  }
  let base = inverse(root)
  let hist_change : HistChange = {
    from: Pos::new(change.from.line, base.from_ch),
    to: Pos::new(change_end(change).line, base.to_ch),
    text: base.text,
    origin: None,
    full: change.full,
    view_edits: Map([]),
    spans: Map([]),
  }
  fn capture(view : Doc, shared : Bool) {
    if !physical_equal(root, view) &&
      change.from.line <= view.last_line() &&
      change.to.line >= view.first {
      let visible = inverse(view)
      let offset = imax(view.first, change.from.line) -
        imax(root.first, change.from.line)
      // Keep global line offsets so normal clipping still chooses the right
      // row when undo moves the slice. Only substitute rows it actually held.
      let mut rows = base.text
      for i, line in visible.text {
        let j = offset + i
        if j >= 0 && j < rows.length() && rows[j] != line {
          if physical_equal(rows, base.text) {
            rows = rows.copy()
          }
          rows[j] = line
        }
      }
      let from_ch = if is_line(view, change.from.line) {
        visible.from_ch
      } else {
        base.from_ch
      }
      let to_ch = if is_line(view, change.from.line) || change.text.length() > 1 {
        visible.to_ch
      } else {
        base.to_ch
      }
      if !physical_equal(rows, base.text) ||
        base.from_ch != from_ch ||
        base.to_ch != to_ch {
        hist_change.view_edits[view.history_key] = {
          from_ch,
          to_ch,
          text: rows,
        }
      }
    }
    attach_local_spans(
      view,
      root,
      hist_change,
      change.from.line,
      change.to.line + 1,
      shared_only=!shared,
    )
  }
  capture(doc, true)
  linked_docs(doc, capture)
  hist_change
}

///|
fn HistChange::change_for(
  self : HistChange,
  doc : Doc,
  change : ChangeObj,
) -> ChangeObj {
  if self.view_edits.get(doc.history_key) is Some(edit) {
    {
      ..change,
      from: Pos::new(change.from.line, edit.from_ch),
      to: Pos::new(change.to.line, edit.to_ch),
      text: edit.text,
    }
  } else {
    change
  }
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
      if cmp(change.from, change.to) == 0 &&
        cmp(change.from, last.to) == 0 &&
        doc.linked.is_empty() &&
        last.view_edits.is_empty() {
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
/// A new slice starts with its parent's version of each line, including
/// divergent boundary text. Older undo and redo entries must follow it too.
fn Doc::inherit_view_history(self : Doc, child : Doc) -> Unit {
  let nested = !physical_equal(self, self.link_root())
  self.each_linked_history_change(change => {
    if change.view_edits.get(self.history_key) is Some(edit) {
      change.view_edits[child.history_key] = edit
    }
    if nested && change.spans.get(self.id) is Some(rows) {
      change.spans[child.id] = rows.map((_, spans) => {
        spans.filter_map(span => {
          guard span.marker.parent is Some(shared) &&
            shared.history_copy(child) is Some(marker) else {
            return None
          }
          Some({ ..span, marker, })
        })
      })
    }
  })
}

///|
fn Doc::each_linked_history_change(
  self : Doc,
  f : (HistChange) -> Unit,
) -> Unit {
  let seen = []
  fn visit(history : History) {
    if index_of_phys(seen, history) != -1 {
      return
    }
    seen.push(history)
    for stack in [history.done, history.undone] {
      for event in stack {
        if event is Changes(group) {
          for change in group.changes {
            f(change)
          }
        }
      }
    }
  }
  visit(self.history)
  linked_docs(self, (view, _) => visit(view.history))
}

///|
fn Doc::prune_view_history(self : Doc) -> Unit {
  let ids : Set[Int32] = Set::from_array([self.id])
  let keys : Set[String] = Set::from_array([self.history_key])
  linked_docs(self, (view, _) => {
    ids.insert(view.id)
    keys.insert(view.history_key)
  })
  self.each_linked_history_change(change => {
    change.view_edits.retain((key, _) => keys.contains(key))
    change.spans.retain((id, _) => ids.contains(id))
  })
}

///|
/// Used to store marked span information in the history.
fn attach_local_spans(
  doc : Doc,
  root : Doc,
  change : HistChange,
  from : Int32,
  to : Int32,
  shared_only~ : Bool = false,
) -> Unit {
  let mut n = imax(doc.first, from) - from
  doc.iter_range(imax(doc.first, from), imin(doc.first + doc.size(), to), line => {
    let spans = line.marked_spans.map(items => {
      if shared_only {
        items.filter(s => s.marker.parent is Some(_))
      } else {
        items
      }
    })
    // A mark on a parent's discarded prefix was never present in the slice.
    // Preserve that absence even when the slice has no other marks to save.
    let root_line = if !physical_equal(root, doc) && is_line(root, from + n) {
      Some(get_line(root, from + n))
    } else {
      None
    }
    if (spans is Some(items) && !items.is_empty()) ||
      (root_line is Some(source) && source.marked_spans is Some(_)) {
      let existing = match change.spans.get(doc.id) {
        Some(e) => e
        None => {
          let e = Map([])
          change.spans[doc.id] = e
          e
        }
      }
      existing[n] = spans.unwrap_or([])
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
  saved : HistChange,
  edit : ChangeObj,
  clip_left~ : Bool,
) -> Array[Array[MarkedSpan]?]? {
  let own = saved.spans.get(doc.id)
  let root = doc.link_root()
  let primary = if physical_equal(doc, root) {
    None
  } else {
    saved.spans.get(root.id)
  }
  if own is None && primary is None {
    return None
  }
  let offset = if clip_left { saved.text.length() - 1 } else { 0 }
  if physical_equal(doc, root) && edit.text.length() == saved.text.length() {
    return own.map(lines => {
      Array::makei(edit.text.length(), i => remove_cleared_spans(lines.get(i)))
    })
  }
  let last = doc.last_line() +
    edit.text.length() -
    1 -
    (edit.to.line - edit.from.line)
  let prefix = imin(edit.from.ch, get_line(doc, edit.from.line).text.length())
  let suffix = imax(0, get_line(doc, edit.to.line).text.length() - edit.to.ch)
  Array::makei(edit.text.length(), i => {
    let index = offset + i
    let line = edit.from.line + i
    let size = edit.text[i].length() +
      (if i == 0 { prefix } else { 0 }) +
      (if i == edit.text.length() - 1 { suffix } else { 0 })
    let own_line = own.bind(lines => lines.get(index))
    let root_line = primary.bind(lines => lines.get(index))
    if own_line is None && root_line is None {
      return None
    }
    let result : Array[MarkedSpan] = []
    let primary_spans : Map[Int32, MarkedSpan] = Map([])
    if root_line is Some(items) {
      for span in items {
        if span.marker.parent is Some(shared) && !shared.explicitly_cleared {
          primary_spans[shared.id] = span
        }
      }
    }
    if own_line is Some(items) {
      for span in items {
        guard !span.marker.explicitly_cleared else { continue }
        // Keep actual local columns on a divergent boundary line. A
        // continuation in the parent can extend into a newly gained row.
        let shape = if span.marker.parent is Some(shared) &&
          primary_spans.remove_and_get(shared.id) is Some(primary) {
          {
            ..span,
            from: primary.from.bind(_ => span.from),
            to: primary.to.bind(_ => span.to),
          }
        } else {
          span
        }
        if project_saved_span(shape, line == doc.first, line == last, size, 0)
          is Some(s) {
          result.push(s)
        }
      }
    }
    for _, span in primary_spans {
      // An empty intersection can become the closing/opening endpoint of
      // a range when the restored view gains the adjacent line.
      if own_line is Some(_) &&
        !(span.from is None && span.to == Some(0) && line != doc.first) &&
        !(span.to is None && span.from == Some(size) && line != last) {
        continue
      }
      guard span.marker.parent is Some(shared) &&
        shared.history_copy(doc) is Some(copy) else {
        continue
      }
      let shift = if clip_left && index == 0 { saved.from.ch } else { 0 }
      if project_saved_span(
          { ..span, marker: copy, },
          line == doc.first,
          line == last,
          size,
          shift,
        )
        is Some(s) {
        result.push(s)
      }
    }
    if result.is_empty() {
      None
    } else {
      Some(result)
    }
  })
  |> Some
}

///|
// A view's first and last lines need real endpoints, even when the parent
// span continues past them. These are the view's bounds after the replay.
fn project_saved_span(
  span : MarkedSpan,
  first : Bool,
  last : Bool,
  length : Int32,
  shift : Int32,
) -> MarkedSpan? {
  let from = match span.from {
    Some(ch) => Some((ch - shift).clamp(min=0, max=length))
    None if first => Some(0)
    None => None
  }
  let to = match span.to {
    Some(ch) => Some((ch - shift).clamp(min=0, max=length))
    None if last => Some(length)
    None => None
  }
  if span.marker.opts.clear_when_empty &&
    from is Some(ch) &&
    to == Some(ch) &&
    !(length == 0 &&
    span.marker.parent is Some(_) &&
    span.from is None &&
    span.to is None) {
    None
  } else {
    Some({ ..span, from, to, })
  }
}

///|
/// Used for un/re-doing changes from the history. Combines the result of
/// computing the existing spans with the set of spans that existed in the
/// history.
fn merge_old_spans(
  doc : Doc,
  change : HistChange,
  stretched : Array[Array[MarkedSpan]?]?,
  edit : ChangeObj,
  clip_left~ : Bool,
) -> Array[Array[MarkedSpan]?]? {
  let old = get_old_spans(doc, change, edit, clip_left~)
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
/// Live entries use the root's edit by default. In an export each child
/// inherits from its immediate parent, including children opened later.
fn HistChange::export_for(self : HistChange, caller : Doc) -> HistChange {
  if self.view_edits.is_empty() {
    return self
  }
  let base : ViewHistoryEdit = {
    from_ch: self.from.ch,
    to_ch: self.to.ch,
    text: self.text,
  }
  let exported = self.view_edits.get(caller.history_key).unwrap_or(base)
  let edits = Map([])
  fn visit(view : Doc, inherited : ViewHistoryEdit) {
    let edit = self.view_edits.get(view.history_key).unwrap_or(base)
    if edit != inherited {
      edits[view.history_key] = edit
    }
    for link in view.linked {
      if !link.is_parent {
        visit(link.doc, edit)
      }
    }
  }
  visit(caller.link_root(), exported)
  {
    ..self,
    from: Pos::new(self.from.line, exported.from_ch),
    to: Pos::new(self.to.line, exported.to_ch),
    text: exported.text,
    view_edits: edits,
  }
}

///|
/// The export's default is the caller's version. Any view added after
/// export inherits its parent's version of that history entry.
fn HistChange::import_for(self : HistChange, caller : Doc) -> HistChange {
  if self.view_edits.is_empty() {
    return self
  }
  if caller.linked.is_empty() {
    return { ..self, view_edits: Map([]), }
  }
  let exported : ViewHistoryEdit = {
    from_ch: self.from.ch,
    to_ch: self.to.ch,
    text: self.text,
  }
  let root = caller.link_root()
  fn version(view : Doc, parent : ViewHistoryEdit) -> ViewHistoryEdit {
    if physical_equal(view, caller) {
      exported
    } else {
      self.view_edits.get(view.history_key).unwrap_or(parent)
    }
  }
  let base = version(root, exported)
  let edits = Map([])
  fn descend(parent : Doc, parent_edit : ViewHistoryEdit) {
    for link in parent.linked {
      if !link.is_parent {
        let edit = version(link.doc, parent_edit)
        if edit != base {
          edits[link.doc.history_key] = edit
        }
        descend(link.doc, edit)
      }
    }
  }
  descend(root, base)
  {
    ..self,
    from: Pos::new(self.from.line, base.from_ch),
    to: Pos::new(self.to.line, base.to_ch),
    text: base.text,
    view_edits: edits,
  }
}

///|
/// Used both to provide a copy in getHistory, and, when detaching a
/// document, to split the history in two.
fn copy_history_array(
  events : Array[HistEvent],
  new_group? : Array[Int32],
  default_for? : Doc,
  imported_into? : Doc,
  instantiate_sel~ : Bool = false,
) -> Array[HistEvent] {
  let copy = []
  for event in events {
    match event {
      Sel(s) => copy.push(Sel(if instantiate_sel { s.deep_copy() } else { s }))
      Changes(ev) => {
        let new_changes = []
        for change in ev.changes {
          let mut nc : HistChange = {
            from: change.from,
            to: change.to,
            text: change.text,
            origin: None,
            full: change.full,
            view_edits: change.view_edits.map((_, v) => {
              ..v,
              text: v.text.copy(),
            }),
            spans: Map([]),
          }
          if imported_into is Some(doc) {
            nc = nc.import_for(doc)
          } else if default_for is Some(doc) {
            nc = nc.export_for(doc)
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
