// Mouse event handling.

///|
let doubleclick_delay : Double = 400.0

///|
priv struct PastClick {
  time : Double
  pos : Pos
  button : Int32
}

///|
fn PastClick::compare(
  self : PastClick,
  time : Double,
  pos : Pos,
  button : Int32,
) -> Bool {
  self.time + doubleclick_delay > time &&
  cmp(pos, self.pos) == 0 &&
  button == self.button
}

///|
let last_click : Ref[PastClick?] = { val: None, }

///|
let last_double_click : Ref[PastClick?] = { val: None, }

///|
fn click_repeat(pos : Pos, button : Int32) -> String {
  let now = @js.now()
  match last_double_click.val {
    Some(d) =>
      if d.compare(now, pos, button) {
        last_click.val = None
        last_double_click.val = None
        return "triple"
      }
    None => ()
  }
  match last_click.val {
    Some(c) =>
      if c.compare(now, pos, button) {
        last_double_click.val = Some({ time: now, pos, button, })
        last_click.val = None
        return "double"
      }
    None => ()
  }
  last_click.val = Some({ time: now, pos, button, })
  last_double_click.val = None
  "single"
}

///|
fn e_button(e : @js.Event) -> Int32 {
  let mut b = e.which()
  if b == -1 {
    let btn = e.button()
    b = if (btn & 1) != 0 {
      1
    } else if (btn & 2) != 0 {
      3
    } else if (btn & 4) != 0 {
      2
    } else {
      0
    }
  }
  if mac && e.ctrl_key() && b == 1 {
    b = 3
  }
  b
}

///|
/// A mouse down can be a single click, double click, triple click, start of
/// selection drag, start of text drag, new cursor (ctrl-click), rectangle
/// drag (alt-drag), or xwin middle-click-paste. Or it might be a click on
/// something we should not interfere with, such as a scrollbar or widget.
fn on_mouse_down(cm : Editor, e : @js.Event) -> Unit {
  let display = cm.display
  if signal_dom_event(cm, e) ||
    (display.active_touch is Some(_) && display.input.supports_touch()) {
    return
  }
  display.input.ensure_polled()
  display.shift = e.shift_key()
  if event_in_widget(display, e) {
    if !webkit {
      // Briefly turn off draggability, to allow widgets to do normal
      // dragging things.
      display.scroller.set_draggable(false)
      ignore(@js.set_timeout(() => display.scroller.set_draggable(true), 100))
    }
    return
  }
  if click_in_gutter(cm, e) {
    return
  }
  let pos = pos_from_mouse(cm, e)
  let button = e_button(e)
  let repeat = match pos {
    Some(p) => click_repeat(p, button)
    None => "single"
  }
  cm.win().focus()

  // #3261: make sure, that we're not starting a second selection
  if button == 1 {
    match cm.state.selecting_text {
      Some(f) => f(Some(e))
      None => ()
    }
  }
  match pos {
    Some(p) => if handle_mapped_button(cm, button, p, repeat, e) { return }
    None => ()
  }
  if button == 1 {
    match pos {
      Some(p) => left_button_down(cm, p, repeat, e)
      None => if e.target() == display.scroller { e.prevent_default() }
    }
  } else if button == 2 {
    match pos {
      Some(p) => extend_selection(cm.doc, p)
      None => ()
    }
    ignore(@js.set_timeout(() => display.input.focus(), 20))
  } else if button == 3 {
    if capture_right_click {
      cm.display.input.on_context_menu(e)
    } else {
      delay_blur_event(cm)
    }
  }
}

///|
fn handle_mapped_button(
  cm : Editor,
  button : Int32,
  pos : Pos,
  repeat : String,
  event : @js.Event,
) -> Bool {
  let mut name = "Click"
  if repeat == "double" {
    name = "Double" + name
  } else if repeat == "triple" {
    name = "Triple" + name
  }
  name = (if button == 1 {
      "Left"
    } else if button == 2 {
      "Middle"
    } else {
      "Right"
    }) +
    name
  dispatch_key(cm, add_modifier_names(name, event), event, bound => {
    let f = match bound {
      Cmd(n) =>
        match find_command(n) {
          Some(f) => f
          None => return false
        }
      Fn(f) => f
      _ => return false
    }
    if cm.is_read_only() {
      cm.state.suppress_edits = true
    }
    binding_pos.val = Some(pos)
    let done = try {
      f(cm)
      true
    } catch {
      _ => false
    }
    binding_pos.val = None
    cm.state.suppress_edits = false
    done
  })
}

///|
let binding_pos : Ref[Pos?] = { val: None, }

///|
/// While a mouse binding runs, the document position that was clicked.
pub fn current_binding_pos() -> Pos? {
  binding_pos.val
}

///|
fn configure_mouse(
  cm : Editor,
  repeat : String,
  event : @js.Event,
) -> MouseConfig {
  let value = match cm.options.configure_mouse {
    Some(f) => f(cm, repeat, event)
    None =>
      {
        unit: "",
        unit_fn: None,
        extending: false,
        add_new: false,
        move_on_drag: true,
      }
  }
  let defaults_needed = cm.options.configure_mouse is None
  if value.unit == "" && value.unit_fn is None {
    let rect = if chrome_os {
      event.shift_key() && event.meta_key()
    } else {
      event.alt_key()
    }
    value.unit = if rect {
      "rectangle"
    } else if repeat == "single" {
      "char"
    } else if repeat == "double" {
      "word"
    } else {
      "line"
    }
  }
  if defaults_needed || cm.doc.extending {
    value.extending = cm.doc.extending || event.shift_key()
  }
  if defaults_needed {
    value.add_new = if mac { event.meta_key() } else { event.ctrl_key() }
    value.move_on_drag = !(if mac { event.alt_key() } else { event.ctrl_key() })
  }
  value
}

///|
fn left_button_down(
  cm : Editor,
  pos : Pos,
  repeat : String,
  event : @js.Event,
) -> Unit {
  if ie {
    ignore(@js.set_timeout(() => ensure_focus(cm), 0))
  } else {
    cm.cur_op.unwrap().focus = active_elt(cm.root())
  }
  let behavior = configure_mouse(cm, repeat, event)
  let sel = cm.doc.sel
  let contained = sel.contains(pos)
  if cm.options.drag_drop &&
    drag_and_drop &&
    !cm.is_read_only() &&
    repeat == "single" &&
    contained > -1 &&
    (cmp(sel.ranges[contained].from(), pos) < 0 || pos.x_rel > 0.0) &&
    (cmp(sel.ranges[contained].to(), pos) > 0 || pos.x_rel < 0.0) {
    left_button_start_drag(cm, event, pos, behavior)
  } else {
    left_button_select(cm, event, pos, behavior)
  }
}

///|
/// Start a text drag. When it ends, see if any dragging actually happened,
/// and treat as a click if it didn't.
fn left_button_start_drag(
  cm : Editor,
  event : @js.Event,
  pos : Pos,
  behavior : MouseConfig,
) -> Unit {
  let display = cm.display
  let mut moved = false
  let owner = display.wrapper.owner_document()
  let mouse_move = (e2 : @js.Event) => {
    moved = moved ||
      dabs(event.client_x() - e2.client_x()) +
      dabs(event.client_y() - e2.client_y()) >=
      10.0
  }
  let drag_start = (_ : @js.Event) => moved = true
  let drag_end_ref : Ref[(@js.Event) -> Unit] = { val: _ => (), }
  let drag_end = (e : @js.Event) => {
    run_in_op(cm, () => {
      if webkit {
        display.scroller.set_draggable(false)
      }
      cm.state.dragging_text = None
      if cm.state.delaying_blur_event {
        if cm.has_focus() {
          cm.state.delaying_blur_event = false
        } else {
          delay_blur_event(cm)
        }
      }
      owner.remove_event_listener("mouseup", drag_end_ref.val)
      owner.remove_event_listener("mousemove", mouse_move)
      display.scroller.remove_event_listener("dragstart", drag_start)
      display.scroller.remove_event_listener("drop", drag_end_ref.val)
      if !moved {
        e.prevent_default()
        if !behavior.add_new {
          extend_selection(cm.doc, pos, extend_=behavior.extending)
        }
        // Work around unexplainable focus problem in Chrome (#3081)
        if webkit && !safari {
          ignore(
            @js.set_timeout(
              () => {
                match owner.body() {
                  Some(b) => b.focus_prevent_scroll()
                  None => ()
                }
                display.input.focus()
              },
              20,
            ),
          )
        } else {
          display.input.focus()
        }
      }
    })
  }
  drag_end_ref.val = drag_end
  // Let the drag handler handle this.
  if webkit {
    display.scroller.set_draggable(true)
  }
  cm.state.dragging_text = Some({ f: drag_end, copy: !behavior.move_on_drag, })
  owner.add_event_listener("mouseup", drag_end)
  owner.add_event_listener("mousemove", mouse_move)
  display.scroller.add_event_listener("dragstart", drag_start)
  display.scroller.add_event_listener("drop", drag_end)
  cm.state.delaying_blur_event = true
  ignore(@js.set_timeout(() => display.input.focus(), 20))
}

///|
fn range_for_unit(cm : Editor, pos : Pos, behavior : MouseConfig) -> Range {
  match behavior.unit_fn {
    Some(f) => {
      let (from, to) = f(cm, pos)
      return Range::new(from, to)
    }
    None => ()
  }
  match behavior.unit {
    "char" => Range::new(pos, pos)
    "word" => cm.find_word_at(pos)
    _ =>
      Range::new(
        Pos::new(pos.line, 0),
        clip_pos(cm.doc, Pos::new(pos.line + 1, 0)),
      )
  }
}

///|
/// Normal selection, as opposed to text dragging.
fn left_button_select(
  cm : Editor,
  event : @js.Event,
  start : Pos,
  behavior : MouseConfig,
) -> Unit {
  if ie {
    delay_blur_event(cm)
  }
  let display = cm.display
  let doc = cm.doc
  event.prevent_default()
  let mut start = start
  let mut our_range : Range = doc.sel.primary()
  let mut our_index = doc.sel.prim_index
  let mut start_sel = doc.sel
  let ranges = start_sel.ranges
  if behavior.add_new && !behavior.extending {
    our_index = doc.sel.contains(start)
    our_range = if our_index > -1 {
      ranges[our_index]
    } else {
      Range::new(start, start)
    }
  }
  if behavior.unit == "rectangle" {
    if !behavior.add_new {
      our_range = Range::new(start, start)
    }
    start = pos_from_mouse(cm, event, liberal=true, for_rect=true).unwrap_or(
      start,
    )
    our_index = -1
  } else {
    let range = range_for_unit(cm, start, behavior)
    our_range = if behavior.extending {
      extend_range(
        our_range,
        range.anchor,
        Some(range.head),
        behavior.extending,
      )
    } else {
      range
    }
  }
  if !behavior.add_new {
    our_index = 0
    set_selection(doc, Selection::new([our_range], 0), origin="*mouse")
    start_sel = doc.sel
  } else if our_index == -1 {
    our_index = ranges.length()
    let rs = ranges.copy()
    rs.push(our_range)
    set_selection(
      doc,
      normalize_selection(Some(cm), rs, our_index),
      scroll=false,
      origin="*mouse",
    )
  } else if ranges.length() > 1 &&
    ranges[our_index].empty() &&
    behavior.unit == "char" &&
    !behavior.extending {
    let rs = ranges[0:our_index].to_owned()
    for r in ranges[our_index + 1:] {
      rs.push(r)
    }
    set_selection(
      doc,
      normalize_selection(Some(cm), rs, 0),
      scroll=false,
      origin="*mouse",
    )
    start_sel = doc.sel
  } else {
    replace_one_selection(doc, our_index, our_range, origin="*mouse")
  }
  let mut last_pos = start
  let extend_to = (pos : Pos) => {
    if cmp(last_pos, pos) == 0 {
      return
    }
    last_pos = pos
    if behavior.unit == "rectangle" {
      let ranges = []
      let tab_size = cm.options.tab_size
      let start_col = @mode.count_column(
        get_line(doc, start.line).text,
        end=start.ch,
        tab_size,
      )
      let pos_col = @mode.count_column(
        get_line(doc, pos.line).text,
        end=pos.ch,
        tab_size,
      )
      let left = imin(start_col, pos_col)
      let right = imax(start_col, pos_col)
      let end = imin(cm.doc.last_line(), imax(start.line, pos.line))
      for line in imin(start.line, pos.line)..<=end {
        let text = get_line(doc, line).text
        let left_pos = @mode.find_column(text, left, tab_size)
        if left == right {
          ranges.push(
            Range::new(Pos::new(line, left_pos), Pos::new(line, left_pos)),
          )
        } else if text.length() > left_pos {
          ranges.push(
            Range::new(
              Pos::new(line, left_pos),
              Pos::new(line, @mode.find_column(text, right, tab_size)),
            ),
          )
        }
      }
      if ranges.length() == 0 {
        ranges.push(Range::new(start, start))
      }
      let rs = start_sel.ranges[0:imax(
        0,
        imin(our_index, start_sel.ranges.length()),
      )].to_owned()
      for r in ranges {
        rs.push(r)
      }
      set_selection(
        doc,
        normalize_selection(Some(cm), rs, our_index),
        origin="*mouse",
        scroll=false,
      )
      cm.scroll_into_view(pos~)
    } else {
      let old_range = our_range
      let range = range_for_unit(cm, pos, behavior)
      let mut anchor = old_range.anchor
      let head = if cmp(range.anchor, anchor) > 0 {
        anchor = min_pos(old_range.from(), range.anchor)
        range.head
      } else {
        anchor = max_pos(old_range.to(), range.head)
        range.anchor
      }
      let ranges = start_sel.ranges.copy()
      ranges[our_index] = bidi_simplify(
        cm,
        Range::new(clip_pos(doc, anchor), head),
      )
      set_selection(
        doc,
        normalize_selection(Some(cm), ranges, our_index),
        origin="*mouse",
      )
    }
  }
  let editor_size = display.wrapper.get_bounding_client_rect()
  // Used to ensure timeout re-tries don't fire when another extend happened
  // in the meantime.
  let mut counter = 0
  fn extend_sel(e : @js.Event) -> Unit {
    counter += 1
    let cur_count = counter
    guard pos_from_mouse(
        cm,
        e,
        liberal=true,
        for_rect=behavior.unit == "rectangle",
      )
      is Some(cur) else {
      return
    }
    if cmp(cur, last_pos) != 0 {
      cm.cur_op.unwrap().focus = active_elt(cm.root())
      extend_to(cur)
      let visible = visible_lines(display, doc, None)
      if cur.line >= visible.to || cur.line < visible.from {
        ignore(
          @js.set_timeout(
            () => run_in_op(cm, () => if counter == cur_count { extend_sel(e) }),
            150,
          ),
        )
      }
    } else {
      let outside = if e.client_y() < editor_size.top() {
        -20.0
      } else if e.client_y() > editor_size.bottom() {
        20.0
      } else {
        0.0
      }
      if outside != 0.0 {
        ignore(
          @js.set_timeout(
            () => {
              run_in_op(cm, () => {
                if counter != cur_count {
                  return
                }
                display.scroller.set_scroll_top(
                  display.scroller.scroll_top() + outside,
                )
                extend_sel(e)
              })
            },
            50,
          ),
        )
      }
    }
  }

  let owner = display.wrapper.owner_document()
  let move_ref : Ref[(@js.Event) -> Unit] = { val: _ => (), }
  let up_ref : Ref[(@js.Event) -> Unit] = { val: _ => (), }
  let done = (e : @js.Event?) => {
    cm.state.selecting_text = None
    counter = 1 << 30
    // If e is None we interpret this as someone trying to explicitly cancel
    // the selection rather than the user letting go of the mouse button.
    match e {
      Some(e) => {
        e.prevent_default()
        display.input.focus()
      }
      None => ()
    }
    owner.remove_event_listener("mousemove", move_ref.val)
    owner.remove_event_listener("mouseup", up_ref.val)
    doc.history.clear_last_sel_origin()
  }
  let on_move = (e : @js.Event) => {
    run_in_op(cm, () => {
      if e.buttons() == 0 || e_button(e) == 0 {
        done(Some(e))
      } else {
        extend_sel(e)
      }
    })
  }
  let up = (e : @js.Event) => run_in_op(cm, () => done(Some(e)))
  move_ref.val = on_move
  up_ref.val = up
  cm.state.selecting_text = Some(e => run_in_op(cm, () => done(e)))
  owner.add_event_listener("mousemove", on_move)
  owner.add_event_listener("mouseup", up)
}

///|
/// Used when mouse-selecting to adjust the anchor to the proper side of a
/// bidi jump depending on the visual position of the head.
fn bidi_simplify(cm : Editor, range : Range) -> Range {
  let anchor = range.anchor
  let head = range.head
  let anchor_line = get_line(cm.doc, anchor.line)
  if cmp(anchor, head) == 0 && anchor.sticky == head.sticky {
    return range
  }
  guard get_order(anchor_line, cm.doc.direction) is Parts(order) else {
    return range
  }
  let index = @model.get_bidi_part_at(order, anchor.ch, anchor.sticky).unwrap_or(
    0,
  )
  let part = order[index]
  if part.from != anchor.ch && part.to != anchor.ch {
    return range
  }
  let boundary = index +
    (if (part.from == anchor.ch) == (part.level != 1) { 0 } else { 1 })
  if boundary == 0 || boundary == order.length() {
    return range
  }
  // Compute the relative visual position of the head compared to the anchor
  // (<0 is to the left, >0 to the right)
  let left_side = if head.line != anchor.line {
    (head.line - anchor.line) * (if cm.doc.direction == "ltr" { 1 } else { -1 }) >
    0
  } else {
    let head_index = @model.get_bidi_part_at(order, head.ch, head.sticky).unwrap_or(
      0,
    )
    let d = head_index - index
    let dir = if d != 0 {
      d
    } else {
      (head.ch - anchor.ch) * (if part.level == 1 { -1 } else { 1 })
    }
    if head_index == boundary - 1 || head_index == boundary {
      dir < 0
    } else {
      dir > 0
    }
  }
  let use_part = order[boundary + (if left_side { -1 } else { 0 })]
  let from = left_side == (use_part.level == 1)
  let ch = if from { use_part.from } else { use_part.to }
  let sticky : Sticky = if from { After } else { Before }
  if anchor.ch == ch && anchor.sticky == Some(sticky) {
    range
  } else {
    Range::new(Pos::new(anchor.line, ch, sticky~), head)
  }
}

///|
/// Determines whether an event happened in the gutter, and fires the
/// handlers for the corresponding event.
fn gutter_event(
  cm : Editor,
  e : @js.Event,
  ty : String,
  prevent : Bool,
) -> Bool {
  let (m_x, m_y) = if e.touch_count() > 0 {
    (e.touch_client_x(0), e.touch_client_y(0))
  } else if e.has_client_x() {
    (e.client_x(), e.client_y())
  } else {
    return false
  }
  if m_x >= math_floor(cm.display.gutters.get_bounding_client_rect().right()) {
    return false
  }
  if prevent {
    e.prevent_default()
  }
  let display = cm.display
  let line_box = display.line_div.get_bounding_client_rect()
  if m_y > line_box.bottom() || !cm.emitter.has_handler(ty) {
    return e.default_prevented()
  }
  let m_y = m_y - (line_box.top() - display.view_offset)
  for i, gutter in cm.display.gutter_specs {
    if i >= display.gutters.child_count() {
      break
    }
    let g = display.gutters.child_at(i)
    if g.get_bounding_client_rect().right() >= m_x {
      let line = line_at_height(cm.doc, m_y)
      cm.emitter.signal(ty, [
        Ed(cm),
        IntArg(line),
        Str(gutter.class_name),
        Ev(e),
      ])
      return e.default_prevented()
    }
  }
  false
}

///|
fn click_in_gutter(cm : Editor, e : @js.Event) -> Bool {
  gutter_event(cm, e, "gutterClick", true)
}

///|
/// To make the context menu work, we need to briefly unhide the textarea
/// (making it as unobtrusive as possible) to let the right-click take
/// effect on it.
fn on_context_menu(cm : Editor, e : @js.Event) -> Unit {
  if event_in_widget(cm.display, e) || context_menu_in_gutter(cm, e) {
    return
  }
  if signal_dom_event(cm, e, override_="contextmenu") {
    return
  }
  if !capture_right_click {
    cm.display.input.on_context_menu(e)
  }
}

///|
fn context_menu_in_gutter(cm : Editor, e : @js.Event) -> Bool {
  if !cm.emitter.has_handler("gutterContextMenu") {
    return false
  }
  gutter_event(cm, e, "gutterContextMenu", false)
}
