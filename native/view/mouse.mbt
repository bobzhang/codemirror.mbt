// Mouse selection, as upstream's leftButtonSelect (edit/mouse_events.js): a
// press selects by its unit (a character, the word after a double click, the
// line after a triple click, a rectangle with Alt); Shift extends the primary
// range, Cmd adds a range (or, clicking a cursor, removes it); dragging then
// extends the pressed range by the same unit. Dragging a selection to move
// its text is not supported.

///|
/// What a press selects, and drags extend by.
priv enum SelectUnit {
  Char
  Word
  Line
  Rectangle
}

///|
/// A press, and the drag that may follow: the range it made (`range`, at
/// `index` of the selection), the selection the drag starts from, and the
/// last position the drag reached.
priv struct Drag {
  unit : SelectUnit
  start : @selection.Pos
  range : @selection.Range
  index : Int32
  ranges : Array[@selection.Range]
  mut last : @selection.Pos
  /// Where the pointer is.
  mut point : @primitives.Point?
  /// What to do when time has passed (upstream's timeouts), after how many
  /// milliseconds, and when that is due once a tick has seen it.
  mut later : Later?
  mut delay : Double
  mut due : Double?
}

///|
/// A drag's timeout: extend again (after the view scrolled to show the
/// selection), or scroll toward the pointer held outside and then extend.
priv enum Later {
  Extend
  ScrollBy(Double)
}

///|
/// The range `unit` takes at `pos` (upstream's rangeForUnit).
fn EditorView::range_for_unit(
  self : EditorView,
  pos : @selection.Pos,
  unit : SelectUnit,
) -> @selection.Range {
  match unit {
    Word => @commands.find_word_at(self.ed, pos)
    Line =>
      @selection.Range::new(
        @selection.Pos::new(pos.line, 0),
        self.ed.doc().clip_pos(@selection.Pos::new(pos.line + 1, 0)),
      )
    Char | Rectangle => @selection.Range::new(pos, pos)
  }
}

///|
/// The position at a point for a rectangle: past a line's end, the column
/// the point is over (upstream's posFromMouse with `forRect`).
fn EditorView::rect_pos_at(
  self : EditorView,
  point : @primitives.Point,
) -> @selection.Pos {
  let pos = self.pos_at(point)
  let len = self.ed.doc().get_line(pos.line).unwrap_or("").length()
  if pos.outside != 0 || (pos.x_rel > 0.0 && pos.ch == len) {
    // Past the line's end (or above or below the document): the column
    // under the point, as a virtual offset past the end, or the offset at it
    // when the point is left of the end.
    let end_col = self.ed.column_at(@selection.Pos::new(pos.line, len))
    let col = ((point.x() - self.text_left() + self.ed.scroll_left()) /
      self.char_width)
      .round()
      .to_int()
      .max(0)
    if col >= end_col {
      @selection.Pos::new(pos.line, len + (col - end_col))
    } else {
      @selection.Pos::new(pos.line, self.ed.ch_at_column(pos.line, col))
    }
  } else {
    pos
  }
}

///|
/// A primary-button press of `clicks` clicks (upstream's configureMouse and
/// leftButtonSelect, on macOS).
fn EditorView::press(
  self : EditorView,
  point : @primitives.Point,
  mods : @primitives.Modifiers,
  clicks : Int32,
) -> Unit {
  // A press without the release of the one before (released outside the
  // window): that gesture is over.
  self.end_drag()
  let doc = self.ed.doc()
  let unit : SelectUnit = if mods.alt() {
    Rectangle
  } else if clicks >= 3 {
    Line
  } else if clicks == 2 {
    Word
  } else {
    Char
  }
  let extending = doc.extending || mods.shift()
  let add_new = mods.meta()
  let start = self.pos_at(point)
  let ranges = doc.list_selections()
  let (our_range, our_index) = if add_new && !extending {
    let i = doc.sel.contains(start)
    if i > -1 {
      (ranges[i], i)
    } else {
      (@selection.Range::new(start, start), -1)
    }
  } else {
    (doc.sel.primary(), doc.sel.prim_index())
  }
  let (start, our_range, our_index) = if unit is Rectangle {
    let range = if add_new {
      our_range
    } else {
      @selection.Range::new(start, start)
    }
    (self.rect_pos_at(point), range, -1)
  } else {
    let range = self.range_for_unit(start, unit)
    let range = if extending {
      @model.extend_range(our_range, range.anchor, Some(range.head), true)
    } else {
      range
    }
    (start, range, our_index)
  }
  let (index, ranges) = if !add_new {
    doc.set_selection(our_range.anchor, head=our_range.head, origin="*mouse")
    (0, doc.list_selections())
  } else if our_index == -1 {
    let all = ranges.copy()
    all.push(our_range)
    doc.set_selections(
      all,
      primary=ranges.length(),
      scroll=false,
      origin="*mouse",
    )
    (ranges.length(), ranges)
  } else if ranges.length() > 1 &&
    ranges[our_index].empty() &&
    unit is Char &&
    !extending {
    // Cmd-clicking a cursor of several removes it.
    let rest = ranges.copy()
    rest.remove(our_index) |> ignore
    doc.set_selections(rest, primary=0, scroll=false, origin="*mouse")
    (our_index, doc.list_selections())
  } else {
    // Upstream's replaceOneSelection: the primary range stays primary.
    let all = ranges.copy()
    all[our_index] = our_range
    doc.set_selections(all, primary=doc.sel.prim_index(), origin="*mouse")
    (our_index, ranges)
  }
  self.drag = Some({
    unit,
    start,
    range: our_range,
    index,
    ranges,
    last: start,
    point: None,
    later: None,
    delay: 0.0,
    due: None,
  })
}

///|
/// The pointer moved (or a drag's timeout fired), as upstream's extend: at
/// a new position, extend the selection to it, and look again in 150 ms
/// when its line was out of view; at the same position held above or below
/// the view, scroll 20 toward it in 50 ms. Whether the selection changed.
fn EditorView::drag_to(self : EditorView, point : @primitives.Point) -> Bool {
  guard self.drag is Some(drag) else { return false }
  drag.point = Some(point)
  drag.later = None
  let pos = if drag.unit is Rectangle {
    self.rect_pos_at(point)
  } else {
    self.pos_at(point)
  }
  if @selection.cmp(drag.last, pos) == 0 {
    let outside = if point.y() < 0.0 {
      -20.0
    } else if point.y() > self.height {
      20.0
    } else {
      0.0
    }
    if outside != 0.0 {
      self.schedule(drag, ScrollBy(outside), 50.0)
    }
    return false
  }
  // Whether the line was in view before the selection scrolls to it.
  let top = self.ed.scroll_top()
  let doc = self.ed.doc()
  let shown_from = @model.line_at_height(doc, top)
  // (Upstream's visibleLines: the end is past the last line shown.)
  let shown_to = @model.line_at_height(doc, top + self.ed.viewport_height()).max(
    shown_from + 1,
  )
  if pos.line < shown_from || pos.line >= shown_to {
    self.schedule(drag, Extend, 150.0)
  }
  self.extend_to(drag, pos)
  true
}

///|
fn EditorView::schedule(
  _ : EditorView,
  drag : Drag,
  later : Later,
  delay : Double,
) -> Unit {
  drag.later = Some(later)
  drag.delay = delay
  drag.due = None
}

///|
/// Extend the pressed range to `pos` (upstream's extendTo).
fn EditorView::extend_to(
  self : EditorView,
  drag : Drag,
  pos : @selection.Pos,
) -> Unit {
  drag.last = pos
  let doc = self.ed.doc()
  if drag.unit is Rectangle {
    self.extend_rectangle(drag, pos)
    return
  }
  let range = self.range_for_unit(pos, drag.unit)
  let old = drag.range
  let (anchor, head) = if @selection.cmp(range.anchor, old.anchor) > 0 {
    (@selection.min_pos(old.from(), range.anchor), range.head)
  } else {
    (@selection.max_pos(old.to(), range.head), range.anchor)
  }
  let ranges = drag.ranges.copy()
  let range = @selection.Range::new(doc.clip_pos(anchor), head)
  // The pressed range's slot (appended when a listener left fewer ranges).
  let primary = if drag.index < ranges.length() {
    ranges[drag.index] = range
    drag.index
  } else {
    ranges.push(range)
    ranges.length() - 1
  }
  doc.set_selections(ranges, primary~, origin="*mouse")
}

///|
/// A rectangle from the press to `pos`: on each line, the columns between
/// them (lines too short for them left out, unless the rectangle is a column
/// of cursors), after the ranges a Cmd-press kept.
fn EditorView::extend_rectangle(
  self : EditorView,
  drag : Drag,
  pos : @selection.Pos,
) -> Unit {
  let doc = self.ed.doc()
  let start = drag.start
  // Columns of the layout's cells, so that no edge splits a character.
  let start_col = self.ed.column_at(start)
  let pos_col = self.ed.column_at(pos)
  let left = start_col.min(pos_col)
  let right = start_col.max(pos_col)
  // The ranges before the pressed one stay; the rectangle follows them.
  let index = drag.index.min(drag.ranges.length())
  let ranges = drag.ranges[0:index].to_owned()
  let last = start.line.max(pos.line).min(doc.last_line())
  for line in start.line.min(pos.line)..<=last {
    let text = doc.get_line(line).unwrap_or("")
    let left_pos = self.ed.ch_at_column(line, left)
    if left == right {
      let p = @selection.Pos::new(line, left_pos)
      ranges.push(@selection.Range::new(p, p))
    } else if text.length() > left_pos {
      ranges.push(
        @selection.Range::new(
          @selection.Pos::new(line, left_pos),
          @selection.Pos::new(line, self.ed.ch_at_column(line, right)),
        ),
      )
    }
  }
  if ranges.length() == index {
    ranges.push(@selection.Range::new(start, start))
  }
  doc.set_selections(ranges, primary=index, scroll=false, origin="*mouse")
  // As upstream's scrollIntoView(pos): the drag's end is shown.
  self.ed.scroll_into_view(pos, pos)
}

///|
/// The button was released (or a gesture ended without it): stop dragging,
/// and, as upstream's leftButtonSelect when done, make the next click's
/// selection a history event of its own.
fn EditorView::end_drag(self : EditorView) -> Unit {
  if self.drag is Some(_) {
    self.ed.doc().history().clear_last_sel_origin()
  }
  self.drag = None
}

///|
/// Time passed (`now_ms`, any steady milliseconds): run a drag's timeout
/// when it is due (its delay counts from the first tick that sees it), as
/// upstream's leftButtonSelect does while the pointer is held outside the
/// view. Whether the view changed.
pub fn EditorView::tick(self : EditorView, now_ms : Double) -> Bool {
  ignore(self.sync_viewport())
  guard self.drag
    is Some({ later: Some(later), point: Some(point), .. } as drag) else {
    return false
  }
  match drag.due {
    None => {
      drag.due = Some(now_ms + drag.delay)
      return false
    }
    Some(due) if now_ms < due => return false
    Some(_) => ()
  }
  drag.later = None
  let before = self.ed.scroll_top()
  match later {
    ScrollBy(dy) => self.ed.scroll_to(before + dy)
    Extend => ()
  }
  let moved = self.drag_to(point)
  // A timeout it set again counts from now.
  match self.drag {
    Some({ later: Some(_), due: None, delay, .. } as d) =>
      d.due = Some(now_ms + delay)
    _ => ()
  }
  moved || self.ed.scroll_top() != before
}
