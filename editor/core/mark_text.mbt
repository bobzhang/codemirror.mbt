// TEXTMARKERS: handles that can be used to clear or find a marked position
// in the document.

///|
let next_marker_id : Ref[Int32] = { val: 0, }

///|
fn TextMarker::new(doc : Doc, type_ : String, opts : MarkOptions) -> TextMarker {
  next_marker_id.val += 1
  {
    lines: [],
    type_,
    doc,
    id: next_marker_id.val,
    opts,
    explicitly_cleared: false,
    widget_height: None,
    parent: None,
    shared_markers: None,
    primary: None,
    emitter: Emitter::new(),
  }
}

///|
pub fn TextMarker::is_shared(self : TextMarker) -> Bool {
  self.shared_markers is Some(_)
}

///|
pub fn TextMarker::type_(self : TextMarker) -> String {
  self.type_
}

///|
pub fn TextMarker::options(self : TextMarker) -> MarkOptions {
  self.opts
}

///|
pub fn TextMarker::explicitly_cleared(self : TextMarker) -> Bool {
  self.explicitly_cleared
}

///|
/// Remove the marker.
pub fn TextMarker::clear(self : TextMarker) -> Unit {
  if self.explicitly_cleared {
    return
  }
  match self.shared_markers {
    Some(markers) => {
      self.explicitly_cleared = true
      for m in markers {
        m.clear()
      }
      signal_later(self.emitter, "clear", [])
      return
    }
    None => ()
  }
  let cm = self.doc.cm
  let with_op = match cm {
    Some(cm) => cm.cur_op is None
    None => false
  }
  if with_op {
    start_operation(cm.unwrap())
  }
  if self.emitter.has_handler("clear") {
    match self.find_range() {
      Some((from, to)) =>
        signal_later(self.emitter, "clear", [PosArg(from), PosArg(to)])
      None => ()
    }
  }
  let mut min : Int32? = None
  let mut max : Int32? = None
  let detached_start = if cm is None && self.opts.collapsed {
    self.find_line_obj(-1).map(pair => visual_line(pair.0))
  } else {
    None
  }
  for line in self.lines {
    let span = get_marked_span_for(line.marked_spans, self).unwrap()
    match cm {
      Some(cm) =>
        if !self.opts.collapsed {
          reg_line_change(cm, line_no_(line), "text")
        } else {
          if span.to is Some(_) {
            max = line_no(line)
          }
          if span.from is Some(_) {
            min = line_no(line)
          }
        }
      None => ()
    }
    line.marked_spans = remove_marked_span(line.marked_spans.unwrap(), span)
    if cm is Some(cm) &&
      self.opts.collapsed &&
      line.height == 0.0 &&
      !line_is_hidden(self.doc, line) {
      update_line_height(line, text_height(cm.display))
    }
  }
  if detached_start is Some(start) {
    for line in self.lines {
      refresh_detached_line_height(self.doc, line)
    }
    refresh_detached_line_height(self.doc, start)
  }
  match cm {
    Some(cm) =>
      if self.opts.collapsed && !cm.options.line_wrapping {
        for l in self.lines {
          let visual = visual_line(l)
          let len = line_length(visual)
          if len > cm.display.max_line_length {
            cm.display.max_line = Some(visual)
            cm.display.max_line_length = len
            cm.display.max_line_changed = true
          }
        }
      }
    None => ()
  }
  match (min, cm) {
    (Some(min), Some(cm)) =>
      if self.opts.collapsed {
        reg_change(cm, from=min, to=max.unwrap_or(min) + 1)
      }
    _ => ()
  }
  self.lines.clear()
  self.explicitly_cleared = true
  if self.opts.is_atomic && self.doc.cant_edit {
    self.doc.cant_edit = false
    match cm {
      Some(cm) => re_check_selection(cm.doc)
      None => ()
    }
  }
  match cm {
    Some(cm) =>
      signal_later(cm.emitter, "markerCleared", [
        Ed(cm),
        Marker(self),
        match min {
          Some(m) => IntArg(m)
          None => Null
        },
        match max {
          Some(m) => IntArg(m)
          None => Null
        },
      ])
    None => ()
  }
  if with_op {
    end_operation(cm.unwrap())
  }
  match self.parent {
    Some(p) => p.clear()
    None => ()
  }
}

///|
fn TextMarker::real(self : TextMarker) -> TextMarker {
  match self.primary {
    Some(p) => p
    None => self
  }
}

///|
/// Find the marker's range. For bookmarks, from == to.
pub fn TextMarker::find_range(self : TextMarker) -> (Pos, Pos)? {
  let m = self.real()
  let mut from : Pos? = None
  let mut to : Pos? = None
  for line in m.lines {
    let span = get_marked_span_for(line.marked_spans, m).unwrap()
    if span.from is Some(f) {
      from = Some(Pos::new(line_no_(line), f))
    }
    if span.to is Some(t) {
      to = Some(Pos::new(line_no_(line), t))
    }
  }
  match (from, to) {
    (Some(f), Some(t)) => Some((f, t))
    (Some(f), None) => Some((f, f))
    _ => None
  }
}

///|
/// Find one side of the marker: -1 for the start, 1 for the end.
pub fn TextMarker::find_side(self : TextMarker, side : Int32) -> Pos? {
  match self.real().find_line_obj(side) {
    Some((line, ch)) => Some(Pos::new(line_no_(line), ch))
    None => None
  }
}

///|
/// Find the marker's position, like `find()` in CodeMirror: the start and
/// end of a range, or the position of a bookmark.
pub fn TextMarker::find(self : TextMarker) -> (Pos, Pos)? {
  if self.real().type_ == "bookmark" {
    match self.find_side(1) {
      Some(p) => Some((p, p))
      None => None
    }
  } else {
    self.find_range()
  }
}

///|
fn TextMarker::find_line_obj(self : TextMarker, side : Int32) -> (Line, Int32)? {
  let m = self.real()
  for line in m.lines {
    let span = get_marked_span_for(line.marked_spans, m).unwrap()
    if side == -1 && span.from is Some(f) {
      return Some((line, f))
    }
    if side == 1 && span.to is Some(t) {
      return Some((line, t))
    }
  }
  None
}

///|
fn TextMarker::find_line_range(
  self : TextMarker,
) -> ((Line, Int32), (Line, Int32))? {
  let m = self.real()
  let mut from : (Line, Int32)? = None
  let mut to : (Line, Int32)? = None
  for line in m.lines {
    let span = get_marked_span_for(line.marked_spans, m).unwrap()
    if span.from is Some(f) {
      from = Some((line, f))
    }
    if span.to is Some(t) {
      to = Some((line, t))
    }
  }
  match (from, to) {
    (Some(f), Some(t)) => Some((f, t))
    _ => None
  }
}

///|
/// Signal that the marker's widget changed and the surrounding layout
/// should be recomputed.
pub fn TextMarker::changed(self : TextMarker) -> Unit {
  guard self.find_line_obj(-1) is Some((line, _)) else { return }
  guard self.doc.cm is Some(cm) else { return }
  run_in_op(cm, () => {
    let line_n = line_no_(line)
    match find_view_for_line(cm, line_n) {
      Some(view) => {
        clear_line_measurement_cache_for(view)
        let op = cm.cur_op.unwrap()
        op.selection_changed = true
        op.force_update = true
      }
      None => ()
    }
    cm.cur_op.unwrap().update_max_line = true
    if !line_is_hidden(self.doc, line) && self.widget_height is Some(old_height) {
      self.widget_height = None
      let d_height = marker_widget_height(self) - old_height
      if d_height != 0.0 {
        update_line_height(line, line.height + d_height)
      }
    }
    signal_later(cm.emitter, "markerChanged", [Ed(cm), Marker(self)])
  })
}

///|
fn TextMarker::attach_line(self : TextMarker, line : Line) -> Unit {
  if self.lines.length() == 0 {
    match self.doc.cm {
      Some(cm) =>
        match cm.cur_op {
          Some(op) => {
            let hidden = op.maybe_hidden_markers
            if hidden is None || index_of_phys(hidden.unwrap(), self) == -1 {
              match op.maybe_unhidden_markers {
                Some(arr) => arr.push(self)
                None => op.maybe_unhidden_markers = Some([self])
              }
            }
          }
          None => ()
        }
      None => ()
    }
  }
  self.lines.push(line)
}

///|
fn TextMarker::detach_line(self : TextMarker, line : Line) -> Unit {
  let i = index_of_phys(self.lines, line)
  if i >= 0 {
    self.lines.remove(i) |> ignore
  }
  if self.lines.length() == 0 {
    match self.doc.cm {
      Some(cm) =>
        match cm.cur_op {
          Some(op) =>
            match op.maybe_hidden_markers {
              Some(arr) => arr.push(self)
              None => op.maybe_hidden_markers = Some([self])
            }
          None => ()
        }
      None => ()
    }
  }
}

///|
fn new_local_marker(
  doc : Doc,
  type_ : String,
  options : MarkOptions,
) -> TextMarker {
  let marker = TextMarker::new(doc, type_, options)
  match options.replaced_with {
    Some(w) => {
      // Showing up as a widget implies collapsed (widget replaces text)
      options.collapsed = true
      let wn = elt_p("span", children=[w], class_name="CodeMirror-widget")
      if !options.handle_mouse_events {
        wn.set_attribute("cm-ignore-events", "true")
      }
      if options.insert_left {
        wn.set_bool_prop("insertLeft", true)
      }
      options.widget_node = Some(wn)
    }
    None => ()
  }
  if options.clear_on_enter {
    marker.emitter.on("beforeCursorEnter", _ => marker.clear())
  }
  marker
}

///|
/// The height of a replacing widget.
fn marker_widget_height(m : TextMarker) -> Double {
  match m.widget_height {
    Some(h) => h
    None =>
      match (m.doc.cm, m.opts.widget_node) {
        (Some(cm), Some(node)) => {
          if !contains(@js.document().body().unwrap(), node) {
            ignore(
              remove_children_and_add(
                cm.display.measure,
                elt("div", children=[node], style="position: relative;"),
              ),
            )
          }
          let h = match node.parent_node() {
            Some(p) => p.offset_height()
            None => 0.0
          }
          m.widget_height = Some(h)
          h
        }
        _ => 0.0
      }
  }
}

///|
/// Create a marker, wire it up to the right lines.
fn mark_text(
  doc : Doc,
  from : Pos,
  to : Pos,
  options : MarkOptions,
  type_ : String,
  record_history~ : Bool = true,
  connect_empty~ : Bool = false,
) -> TextMarker {
  // Shared markers (across linked documents) are handled separately.
  if options.shared {
    return mark_text_shared(doc, from, to, options, type_)
  }
  // Ensure we are in an operation.
  match doc.cm {
    Some(cm) =>
      if cm.cur_op is None {
        return run_in_op(cm, () => {
          mark_text(
            doc,
            from,
            to,
            options,
            type_,
            record_history~,
            connect_empty~,
          )
        })
      }
    None => ()
  }
  let diff = cmp(from, to)
  // Don't connect empty markers unless clearWhenEmpty is false
  if diff > 0 || (diff == 0 && options.clear_when_empty && !connect_empty) {
    return TextMarker::new(doc, type_, options)
  }
  let marker = new_local_marker(doc, type_, options)
  if options.collapsed {
    if conflicting_collapsed_range(doc, from.line, from, to, marker) ||
      (
        from.line != to.line &&
        conflicting_collapsed_range(doc, to.line, from, to, marker)
      ) {
      abort("Inserting collapsed marker partially overlapping an existing one")
    }
    saw_collapsed_spans.val = true
  }
  if record_history && options.add_to_history {
    add_change_to_history(
      doc,
      ChangeObj::new(from, to, [], origin="markText"),
      doc.sel,
      -1,
    )
  }
  let mut cur_line = from.line
  let cm = doc.cm
  let mut update_max_line = false
  doc.iter_range(cur_line, to.line + 1, line => {
    match cm {
      Some(cm) =>
        if options.collapsed &&
          !cm.options.line_wrapping &&
          (match cm.display.max_line {
            Some(ml) => physical_equal(visual_line(line), ml)
            None => false
          }) {
          update_max_line = true
        }
      None => ()
    }
    if options.collapsed && cur_line != from.line {
      update_line_height(line, 0.0)
    }
    add_marked_span(line, {
      marker,
      from: if cur_line == from.line {
        Some(from.ch)
      } else {
        None
      },
      to: if cur_line == to.line {
        Some(to.ch)
      } else {
        None
      },
    })
    cur_line += 1
    false
  })
  // lineIsHidden depends on the presence of the spans, so needs a second
  // pass
  if options.collapsed {
    doc.iter_range(from.line, to.line + 1, line => {
      if line_is_hidden(doc, line) {
        update_line_height(line, 0.0)
      }
      false
    })
  }
  if options.read_only {
    saw_read_only_spans.val = true
    if record_history &&
      (doc.history.done.length() > 0 || doc.history.undone.length() > 0) {
      doc.clear_history()
    }
  }
  if options.collapsed {
    next_marker_id.val += 1
    marker.id = next_marker_id.val
    options.is_atomic = true
  }
  match cm {
    Some(cm) => {
      // Sync editor state
      if update_max_line {
        cm.cur_op.unwrap().update_max_line = true
      }
      if options.collapsed {
        reg_change(cm, from=from.line, to=to.line + 1)
      } else if options.class_name is Some(_) ||
        options.start_style is Some(_) ||
        options.end_style is Some(_) ||
        options.css is Some(_) ||
        options.attributes is Some(_) ||
        options.title is Some(_) {
        for i in from.line..<=to.line {
          reg_line_change(cm, i, "text")
        }
      }
      if options.is_atomic {
        re_check_selection(cm.doc)
      }
      signal_later(cm.emitter, "markerAdded", [Ed(cm), Marker(marker)])
    }
    None => ()
  }
  marker
}

// SHARED TEXTMARKERS

///|
fn mark_text_shared(
  doc : Doc,
  from : Pos,
  to : Pos,
  options : MarkOptions,
  type_ : String,
) -> TextMarker {
  let options = options.copy()
  options.shared = false
  let first = mark_text(doc, from, to, options, type_)
  let markers = [first]
  let mut primary = first
  linked_docs(doc, (d, _) => {
    let m = first.copy_to(d, from, to)
    markers.push(m)
    for l in d.linked {
      if l.is_parent {
        return
      }
    }
    primary = m
  })
  let shared = TextMarker::new(doc, type_, options)
  shared.shared_markers = Some(markers)
  shared.primary = Some(primary)
  for m in markers {
    m.parent = Some(shared)
  }
  shared
}

///|
extern "js" fn clone_node(n : @js.Node) -> @js.Node = "(n) => n.cloneNode(true)"

///|
fn Doc::linked_shared_markers(self : Doc) -> Array[TextMarker] {
  let markers = Map([])
  fn collect(marker : TextMarker) {
    if marker.parent is Some(shared) {
      markers[shared.id] = shared
    }
  }
  self.get_all_marks().each(collect)
  linked_docs(self, (view, _) => view.get_all_marks().each(collect))
  // A temporarily hidden marker can still be restored by either history.
  self.each_linked_history_change(change => {
    for _, rows in change.spans {
      for _, spans in rows {
        for span in spans {
          collect(span.marker)
        }
      }
    }
  })
  markers.values().collect()
}

///|
fn TextMarker::copy_to(
  self : TextMarker,
  doc : Doc,
  from : Pos,
  to : Pos,
  record_history~ : Bool = true,
) -> TextMarker {
  let opts = self.copy_options()
  // A disjoint range has no local extent yet. Preserve its identity for
  // shared history without installing a point marker into this view.
  if self.type_ != "bookmark" &&
    (to.line < doc.first || from.line > doc.last_line()) {
    return new_local_marker(doc, self.type_, opts)
  }
  let from = clip_pos(doc, from)
  let to = clip_pos(doc, to)
  let connect_empty = from == to &&
    self.parent.unwrap_or(self).find_range() is Some((start, end)) &&
    cmp(start, from) < 0 &&
    cmp(from, end) < 0
  if from == to && opts.clear_when_empty && !connect_empty {
    return new_local_marker(doc, self.type_, opts)
  }
  mark_text(doc, from, to, opts, self.type_, record_history~, connect_empty~)
}

///|
fn TextMarker::copy_options(self : TextMarker) -> MarkOptions {
  let opts = self.opts.copy()
  if opts.replaced_with is Some(widget) {
    opts.replaced_with = Some(clone_node(widget))
  }
  opts
}

///|
// A nested view or one linked after a mark disappeared may have no handle
// yet. Restore its local instance without adding a new logical marker.
fn TextMarker::history_copy(self : TextMarker, doc : Doc) -> TextMarker? {
  guard !self.explicitly_cleared &&
    self.shared_markers is Some(copies) &&
    self.primary is Some(primary) else {
    return None
  }
  if copies.iter().find_first(m => physical_equal(m.doc, doc)) is Some(copy) {
    return Some(copy)
  }
  let copy = new_local_marker(doc, primary.type_, primary.copy_options())
  copy.parent = Some(self)
  copies.push(copy)
  Some(copy)
}

///|
fn copy_shared_markers(doc : Doc, source : Doc) -> Unit {
  for marker in source.get_all_marks() {
    guard marker.parent is Some(shared) &&
      marker.find_range() is Some((from, to)) else {
      continue
    }
    let sub = marker.copy_to(doc, from, to, record_history=false)
    shared.shared_markers.unwrap().push(sub)
    sub.parent = Some(shared)
  }
}

///|
fn detach_shared_markers(markers : Array[TextMarker]) -> Unit {
  for marker in markers {
    let primary = marker.primary.unwrap()
    let linked = [primary.doc]
    linked_docs(primary.doc, (d, _) => linked.push(d))
    let subs = marker.shared_markers.unwrap()
    let detached = subs.filter(sub => index_of_phys(linked, sub.doc) < 0)
    if detached.is_empty() {
      continue
    }
    subs.retain(sub => index_of_phys(linked, sub.doc) >= 0)
    if detached is [only] {
      only.parent = None
    } else {
      let root = detached[0].doc.link_root()
      let first = detached
        .iter()
        .find_first(sub => physical_equal(sub.doc, root))
        .unwrap_or(detached[0])
      let shared = TextMarker::new(root, marker.type_, marker.opts)
      shared.primary = Some(first)
      shared.shared_markers = Some(detached)
      for sub in detached {
        sub.parent = Some(shared)
      }
    }
  }
}
