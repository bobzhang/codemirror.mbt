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
  let host = self.doc.host()
  let with_op = match host {
    Some(host) => !host.in_operation()
    None => false
  }
  if with_op {
    host.unwrap().start_operation()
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
  for line in self.lines {
    let span = get_marked_span_for(line.marked_spans, self).unwrap()
    match host {
      Some(host) =>
        if !self.opts.collapsed {
          host.line_changed(line_no_(line), "text")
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
    if span.from is None &&
      self.opts.collapsed &&
      !line_is_hidden(self.doc, line) {
      match host {
        Some(host) => update_line_height(line, host.text_height())
        None => ()
      }
    }
  }
  match host {
    Some(host) =>
      if self.opts.collapsed {
        host.collapsed_lines_revealed(self.lines)
      }
    None => ()
  }
  match (min, host) {
    (Some(min), Some(host)) =>
      if self.opts.collapsed {
        host.lines_changed(min, max.unwrap_or(min) + 1)
      }
    _ => ()
  }
  self.lines.clear()
  self.explicitly_cleared = true
  if self.opts.is_atomic && self.doc.cant_edit {
    self.doc.cant_edit = false
    match host {
      Some(host) => host.recheck_selection()
      None => ()
    }
  }
  match host {
    Some(host) => host.signal_marker_cleared(self, min, max)
    None => ()
  }
  if with_op {
    host.unwrap().end_operation()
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
  guard self.doc.host() is Some(host) else { return }
  host.marker_changed(self, line)
}

///|
fn TextMarker::attach_line(self : TextMarker, line : Line) -> Unit {
  if self.lines.length() == 0 {
    match self.doc.host() {
      Some(host) => host.marker_maybe_unhidden(self)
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
    match self.doc.host() {
      Some(host) => host.marker_maybe_hidden(self)
      None => ()
    }
  }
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
) -> TextMarker {
  // Shared markers (across linked documents) are handled separately.
  if options.shared {
    return mark_text_shared(doc, from, to, options, type_)
  }
  // Ensure we are in an operation.
  match doc.host() {
    Some(host) =>
      if !host.in_operation() {
        return doc.ensure_operation_val(() => {
          mark_text(doc, from, to, options, type_)
        })
      }
    None => ()
  }
  let marker = TextMarker::new(doc, type_, options)
  let diff = cmp(from, to)
  // Don't connect empty markers unless clearWhenEmpty is false
  if diff > 0 || (diff == 0 && options.clear_when_empty) {
    return marker
  }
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
  if options.add_to_history {
    add_change_to_history(
      doc,
      ChangeObj::new(from, to, [], origin="markText"),
      doc.sel,
      -1,
    )
  }
  let mut cur_line = from.line
  let host = doc.host()
  let mut update_max_line = false
  doc.iter_range(cur_line, to.line + 1, line => {
    match host {
      Some(host) =>
        if options.collapsed && host.is_longest_line(visual_line(line)) {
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
  if options.clear_on_enter {
    marker.emitter.on("beforeCursorEnter", _ => marker.clear())
  }
  if options.read_only {
    saw_read_only_spans.val = true
    if doc.history.done.length() > 0 || doc.history.undone.length() > 0 {
      doc.clear_history()
    }
  }
  if options.collapsed {
    next_marker_id.val += 1
    marker.id = next_marker_id.val
    options.is_atomic = true
  }
  match host {
    Some(host) => {
      // Sync editor state
      if update_max_line {
        host.longest_line_may_change()
      }
      if options.collapsed {
        host.lines_changed(from.line, to.line + 1)
      } else if options.class_name is Some(_) ||
        options.start_style is Some(_) ||
        options.end_style is Some(_) ||
        options.css is Some(_) ||
        options.attributes is Some(_) ||
        options.title is Some(_) {
        for i in from.line..<=to.line {
          host.line_changed(i, "text")
        }
      }
      if options.is_atomic {
        host.recheck_selection()
      }
      host.signal_marker_added(marker)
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
  let widget = options.replaced_with
  linked_docs(doc, (d, _) => {
    let opts = options.copy()
    match widget {
      Some(w) => opts.replaced_with = Some(clone_node(w))
      None => ()
    }
    let m = mark_text(d, clip_pos(d, from), clip_pos(d, to), opts, type_)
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
fn find_shared_markers(doc : Doc) -> Array[TextMarker] {
  let out = []
  doc
  .find_marks_raw(Pos::new(doc.first, 0), line_end_pos(doc, doc.last_line()), m => {
    m.parent is Some(_)
  })
  .each(m => if index_of_phys(out, m) == -1 { out.push(m) })
  out
}

///|
fn copy_shared_markers(doc : Doc, markers : Array[TextMarker]) -> Unit {
  for marker in markers {
    guard marker.find_range() is Some((from, to)) else { continue }
    let m_from = clip_pos(doc, from)
    let m_to = clip_pos(doc, to)
    if cmp(m_from, m_to) != 0 {
      let primary = marker.primary.unwrap()
      let sub = mark_text(doc, m_from, m_to, primary.opts.copy(), primary.type_)
      marker.shared_markers.unwrap().push(sub)
      sub.parent = Some(marker)
    }
  }
}

///|
fn detach_shared_markers(markers : Array[TextMarker]) -> Unit {
  for marker in markers {
    let primary = marker.primary.unwrap()
    let linked = [primary.doc]
    linked_docs(primary.doc, (d, _) => linked.push(d))
    let subs = marker.shared_markers.unwrap()
    let mut j = 0
    while j < subs.length() {
      let sub = subs[j]
      if index_of_phys(linked, sub.doc) == -1 {
        sub.parent = None
        subs.remove(j) |> ignore
      } else {
        j += 1
      }
    }
  }
}
