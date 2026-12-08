// The document host of a headless editor: operations, so that one command's
// changes form one history event, and the input state the document reads.
// Nothing is displayed: of the display hooks, only requests to scroll count,
// and the editor scrolls its viewport once the operation ends.

///|
/// A scroll an operation asked for: to the top left, to an offset on one
/// axis, down by a distance, or so as to show a range.
priv enum ScrollRequest {
  Home
  Top(Double)
  Left(Double)
  By(Double)
  Show(@selection.Pos, @selection.Pos)
}

///|
/// Headless operations that run together, as the browser editor's operation
/// group: the first to start owns it; editors whose operations start inside
/// it stay in it (one history event each) until the owner ends it, when the
/// deferred document events are delivered.
priv struct Group {
  batch : Array[() -> Unit]
  members : Array[Ops]
}

///|
let current_group : Ref[Group?] = { val: None, }

///|
struct Ops {
  /// Nesting depth of this host's own operation calls (0 when none).
  mut depth : Int32
  /// Whether this host is in an open group (its operation lasts until the
  /// group ends, even after its own calls return).
  mut in_group : Bool
  /// Whether this host owns the open group.
  mut owner : Bool
  /// The id of the operation in progress, or the last one.
  mut id : Int32
  /// Whether Shift is held (motion extends the selection).
  mut shift : Bool
  /// Whether edits are refused (a read-only editor's commands).
  mut suppress : Bool
  /// The document, while attached (a cycle that `Editor::dispose` breaks).
  mut doc : @model.Doc?
  /// The height of a line.
  line_height : Double
  /// Markers that may have lost or regained their last line this operation.
  maybe_hidden : Array[@model.TextMarker]
  maybe_unhidden : Array[@model.TextMarker]
  /// What the operation asked to scroll, in order (upstream's operation's
  /// `scrollTop` and `scrollToPos`, which later requests resolve).
  scroll_requests : Array[ScrollRequest]
  /// The widest line and its width in cells (upstream's display.maxLine),
  /// or None when it must be found again; and how to measure a line's text
  /// (set by the editor: a cycle that `Editor::dispose` breaks).
  mut widest : (@model.Line, Int32)?
  /// The tab size the widest line was measured with.
  mut widest_tab : Int32
  mut width_of : ((@model.Line) -> Int32)?
  mut tab_of : (() -> Int32)?
  /// Whether the operation changed the document or the selection (as
  /// upstream's operation's updateInput), which ends an input method's
  /// baseline unless the operation is the composition's own.
  mut touched : Bool
  /// How many changes the document has applied (to tell whether an edit
  /// went through).
  mut changes : Int32
  /// How many changes a beforeChange listener canceled.
  mut canceled : Int32
  /// Run when an operation has ended: the editor scrolls (a cycle that
  /// `Editor::dispose` breaks).
  mut after_operation : (() -> Unit)?
}

///|
fn Ops::new(line_height : Double) -> Ops {
  {
    depth: 0,
    in_group: false,
    owner: false,
    id: 0,
    shift: false,
    suppress: false,
    doc: None,
    line_height,
    maybe_hidden: [],
    maybe_unhidden: [],
    scroll_requests: [],
    widest: None,
    widest_tab: 0,
    width_of: None,
    tab_of: None,
    touched: false,
    changes: 0,
    canceled: 0,
    after_operation: None,
  }
}

///|
fn Ops::active(self : Ops) -> Bool {
  self.depth > 0 || self.in_group
}

///|
/// Run `f` in an operation, starting one if none is in progress.
fn Ops::run(self : Ops, f : () -> Unit) -> Unit {
  self.run_raise(() => f()) catch {
    _ => ()
  }
}

///|
/// `run` for work that may raise; the operation ends either way.
fn Ops::run_raise(self : Ops, f : () -> Unit raise) -> Unit raise {
  // `finish` also when a JavaScript exception escapes `f`.
  let mut error : Error? = None
  self.start()
  try_finally(() => f() catch { e => error = Some(e) }, () => self.finish())
  match error {
    Some(e) => raise e
    None => ()
  }
}

///|
/// Start (or nest) an operation. A new one gets a new id, shared by all
/// hosts so that linked documents' histories cannot confuse them, and joins
/// the open group or opens one.
fn Ops::start(self : Ops) -> Unit {
  if !self.active() {
    self.id = @model.next_operation_id()
    self.touched = false
    match current_group.val {
      Some(group) => {
        group.members.push(self)
        self.in_group = true
      }
      None =>
        // Inside a browser editor's operation, its batch collects the events
        // (it ends them; this host does not join its group otherwise).
        if @model.current_deferred_batch() is None {
          let group = { batch: [], members: [self], }
          current_group.val = Some(group)
          @model.set_deferred_batch(Some(group.batch))
          self.in_group = true
          self.owner = true
        }
    }
  }
  self.depth += 1
}

///|
/// End an operation call. When the owner's outermost call ends, the group
/// delivers the deferred events (still inside the operation, so events they
/// cause join it), then reports markers the edits hid or showed, and every
/// host's operation ends.
fn Ops::finish(self : Ops) -> Unit {
  if self.depth == 1 && self.owner {
    guard current_group.val is Some(group) else { abort("no group") }
    // Deliver the deferred events inside the group; close it even if a
    // listener throws (on JavaScript), as the browser editor does.
    try_finally(
      () => {
        let batch = group.batch
        let mut i = 0
        while i < batch.length() {
          batch[i]()
          i += 1
        }
      },
      () => {
        for host in group.members {
          host.in_group = false
        }
        self.owner = false
        self.depth -= 1
        current_group.val = None
        @model.set_deferred_batch(None)
        // Then report markers the edits hid or showed, outside the group (so
        // a listener's edits run as operations of their own), even after a
        // throwing listener.
        // Scroll first, as upstream's endOperation does before signalling.
        for host in group.members {
          host.ended()
        }
        for host in group.members {
          host.report_markers()
        }
      },
    )
    return
  }
  self.depth -= 1
  if self.depth == 0 && !self.in_group {
    // In a browser editor's operation (its batch borrowed): report now, with
    // the operation over, so a listener's edits are operations of their own.
    self.ended()
    self.report_markers()
  }
}

///|
/// The operation is over: let the editor scroll (to the cursor, if asked).
fn Ops::ended(self : Ops) -> Unit {
  match self.after_operation {
    Some(f) => f()
    None => ()
  }
}

///|
/// Signal `hide` and `unhide` on markers whose last line the operation
/// removed or restored, as the browser editor does.
fn Ops::report_markers(self : Ops) -> Unit {
  // Take the lists first: a listener's edits may report markers again.
  let hidden = self.maybe_hidden.copy()
  let unhidden = self.maybe_unhidden.copy()
  self.maybe_hidden.clear()
  self.maybe_hidden.shrink_to_fit()
  self.maybe_unhidden.clear()
  self.maybe_unhidden.shrink_to_fit()
  for m in hidden {
    if m.lines().length() == 0 {
      m.emitter().signal("hide", [])
    }
  }
  for m in unhidden {
    if m.lines().length() > 0 {
      m.emitter().signal("unhide", [])
    }
  }
}

///|
/// The height of `line` in the layout: none when folded away, otherwise a
/// line and its widgets.
fn Ops::line_height_of(
  self : Ops,
  doc : @model.Doc,
  line : @model.Line,
) -> Double {
  if @model.line_is_hidden(doc, line) {
    return 0.0
  }
  let mut h = self.line_height
  for w in line.widgets() {
    h += @model.widget_height(w)
  }
  h
}

///|
impl @model.DocHost for Ops with fn in_operation(self) {
  self.active()
}

///|
impl @model.DocHost for Ops with fn run_in_operation(self, f) {
  self.start()
  try_finally(f, () => self.finish())
}

///|
impl @model.DocHost for Ops with fn operation_id(self) {
  if self.active() {
    Some(self.id)
  } else {
    None
  }
}

///|
impl @model.DocHost for Ops with fn suppress_edits(self) {
  self.suppress
}

///|
impl @model.DocHost for Ops with fn has_handler(_, _) {
  false
}

///|
impl @model.DocHost for Ops with fn signal_before_change(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_before_selection_change(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn change_canceled(self) {
  self.canceled += 1
}

///|
impl @model.DocHost for Ops with fn selection_changed(self) {
  self.touched = true
}

///|
impl @model.DocHost for Ops with fn marker_maybe_unhidden(self, marker) {
  if self.active() &&
    !self.maybe_hidden.iter().any(m => physical_equal(m, marker)) {
    self.maybe_unhidden.push(marker)
  }
}

///|
impl @model.DocHost for Ops with fn marker_maybe_hidden(self, marker) {
  if self.active() {
    self.maybe_hidden.push(marker)
  }
}

///|
impl @model.DocHost for Ops with fn start_operation(self) {
  self.start()
}

///|
impl @model.DocHost for Ops with fn end_operation(self) {
  self.finish()
}

///|
impl @model.DocHost for Ops with fn selections_may_touch(_) {
  false
}

///|
/// CodeMirror's default `historyEventDelay`.
impl @model.DocHost for Ops with fn history_event_delay(_) {
  1250.0
}

///|
impl @model.DocHost for Ops with fn whole_line_update_before(_) {
  true
}

///|
impl @model.DocHost for Ops with fn shift_held(self) {
  self.shift
}

///|
impl @model.DocHost for Ops with fn cursor_hidden(_) {
  false
}

///|
impl @model.DocHost for Ops with fn scroll_range_into_view(self, from, to) {
  self.scroll_requests.push(Show(from, to))
}

///|
impl @model.DocHost for Ops with fn ensure_cursor_visible(self) {
  self.show_cursor()
}

///|
/// Ask to show the primary cursor (as it is now) once the operation ends.
fn Ops::show_cursor(self : Ops) -> Unit {
  match self.doc {
    Some(doc) => {
      let cur = doc.get_cursor()
      self.scroll_requests.push(Show(cur, cur))
    }
    None => ()
  }
}

///|
impl @model.DocHost for Ops with fn scroll_to_top(self) {
  self.scroll_requests.push(Home)
}

///|
impl @model.DocHost for Ops with fn line_changed(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn lines_changed(self, from, to) {
  // A fold made or cleared over these lines may change the widest.
  guard self.doc is Some(doc) else { return }
  let lines = []
  doc.iter_range(
    from.max(doc.first_line()),
    to.min(doc.first_line() + doc.line_count()),
    line => {
      lines.push(line)
      false
    },
  )
  self.recheck_widest(lines)
}

///|
impl @model.DocHost for Ops with fn lines_shifted(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn direction_changed(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn text_height(self) {
  self.line_height
}

///|
impl @model.DocHost for Ops with fn is_longest_line(self, line) {
  match self.widest {
    Some((widest, _)) =>
      physical_equal(line, widest) ||
      physical_equal(@model.visual_line(line), widest)
    None => false
  }
}

///|
impl @model.DocHost for Ops with fn longest_line_may_change(self) {
  self.widest = None
}

///|
impl @model.DocHost for Ops with fn collapsed_lines_revealed(self, lines) {
  match self.doc {
    Some(doc) => {
      for line in lines {
        @model.update_line_height(line, self.line_height_of(doc, line))
      }
      // Lines shown again, or a fold's line now shorter.
      self.recheck_widest(lines)
    }
    None => ()
  }
}

///|
impl @model.DocHost for Ops with fn recheck_selection(self) {
  match self.doc {
    Some(doc) => @model.re_check_selection(doc)
    None => ()
  }
}

///|
impl @model.DocHost for Ops with fn marker_changed(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_marker_added(_, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_marker_cleared(_, _, _, _) {
  ()
}

///|
/// Apply the change as a document without an editor does: update the lines,
/// and move the highlighting frontier back to the change.
impl @model.DocHost for Ops with fn apply_change(self, change, spans) {
  guard self.doc is Some(doc) else { return }
  self.touched = true
  self.changes += 1
  self.check_tab()
  // As upstream's makeChangeSingleDocInEditor: whether the change touches
  // the widest line (then it is found again, unless a changed line is
  // wider).
  let check_start = @model.line_no_(
    @model.visual_line(@model.get_line(doc, change.from.line)),
  )
  let mut recompute = false
  match self.widest {
    Some((widest, _)) =>
      doc.iter_range(check_start, change.to.line + 1, line => {
        if physical_equal(line, widest) {
          recompute = true
        }
        recompute
      })
    None => ()
  }
  @model.update_doc(doc, change, spans, Some(_ => self.line_height))
  // Then the changed lines' real heights, once every restored mark is
  // attached again (a fold is only known whole then), and that of the
  // fold's first line, which an edit to its end can hide or reveal.
  let start = @model.visual_line(@model.get_line(doc, change.from.line))
  @model.update_line_height(start, self.line_height_of(doc, start))
  let from = change.from.line
  doc.iter_range(from, from + change.text.length(), line => {
    @model.update_line_height(line, self.line_height_of(doc, line))
    false
  })
  @model.retreat_frontier(doc, change.from.line)
  match self.widest {
    Some((_, width)) => {
      let mut width = width
      doc.iter_range(check_start, from + change.text.length(), line => {
        let w = self.line_width(line)
        if w > width {
          width = w
          self.widest = Some((line, w))
          recompute = false
        }
        false
      })
      if recompute {
        self.widest = None
      }
    }
    None => ()
  }
}

///|
/// A line's width in cells: none when it is folded into another; for a line
/// that holds a fold, the width of its visual line (replacements included).
fn Ops::line_width(self : Ops, line : @model.Line) -> Int32 {
  if line.height == 0.0 {
    return 0
  }
  match self.width_of {
    Some(f) => f(line)
    None => @model.line_length(line)
  }
}

///|
/// Forget the widest line when the tab size it was measured with changed.
fn Ops::check_tab(self : Ops) -> Unit {
  match self.tab_of {
    Some(tab) => {
      let t = tab()
      if t != self.widest_tab {
        self.widest = None
        self.widest_tab = t
      }
    }
    None => ()
  }
}

///|
/// Lines changed in place (a fold made or cleared over them): the widest
/// line is found again if it is among them, and a line they now show wider
/// takes its place.
fn Ops::recheck_widest(self : Ops, lines : Array[@model.Line]) -> Unit {
  self.check_tab()
  guard self.widest is Some((widest, width)) else { return }
  let mut best = (widest, width)
  for line in lines {
    let vis = @model.visual_line(line)
    if physical_equal(line, widest) || physical_equal(vis, widest) {
      self.widest = None
      return
    }
    let w = self.line_width(vis)
    if w > best.1 {
      best = (vis, w)
    }
  }
  self.widest = Some(best)
}

///|
/// The widest line's width in cells (at `tab`), found again (a scan of the
/// document, as upstream's findMaxLine) when a change or a fold may have
/// narrowed it.
fn Ops::widest_cells(self : Ops, doc : @model.Doc, tab : Int32) -> Int32 {
  // Measured again with another tab size.
  if tab != self.widest_tab {
    self.widest = None
    self.widest_tab = tab
  }
  match self.widest {
    Some((_, width)) => width
    None => {
      let mut best : (@model.Line, Int32)? = None
      doc.iter_range(doc.first_line(), doc.first_line() + doc.line_count(), line => {
        let w = self.line_width(line)
        match best {
          Some((_, b)) if b >= w => ()
          _ => best = Some((line, w))
        }
        false
      })
      self.widest = best
      match best {
        Some((_, w)) => w
        None => 0
      }
    }
  }
}

///|
impl @model.DocHost for Ops with fn measure_marker_widget(_, _) {
  0.0
}

///|
impl @model.DocHost for Ops with fn measure_line_widget(_, _) {
  0.0
}

///|
impl @model.DocHost for Ops with fn line_widget_cleared(_, _, _, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn line_widget_changed(_, _, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn widgets_need_alignment(_) {
  ()
}

///|
impl @model.DocHost for Ops with fn line_widget_added(_, _, _) {
  ()
}

///|
impl @model.DocHost for Ops with fn signal_line_widget_added(_, _, _) {
  ()
}
