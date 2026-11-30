// POSITION MEASUREMENT

///|
fn padding_top(display : Display) -> Double {
  display.line_space.offset_top()
}

///|
fn padding_vert(display : Display) -> Double {
  display.mover.offset_height() - display.line_space.offset_height()
}

///|
fn padding_h(display : Display) -> (Double, Double) {
  match display.cached_padding_h {
    Some(p) => return p
    None => ()
  }
  let e = remove_children_and_add(
    display.measure,
    elt("pre", text="x", class_name="CodeMirror-line-like"),
  )
  let w = @js.window()
  let left = @js.parse_float(w.get_computed_style(e, "paddingLeft"))
  let right = @js.parse_float(w.get_computed_style(e, "paddingRight"))
  let data = (left, right)
  if !left.is_nan() && !right.is_nan() {
    display.cached_padding_h = Some(data)
  }
  data
}

///|
fn scroll_gap(cm : Editor) -> Double {
  scroller_gap - cm.display.native_bar_width
}

///|
fn display_width(cm : Editor) -> Double {
  cm.display.scroller.client_width() - scroll_gap(cm) - cm.display.bar_width
}

///|
fn display_height(cm : Editor) -> Double {
  cm.display.scroller.client_height() - scroll_gap(cm) - cm.display.bar_height
}

///|
/// Ensure the lineView.wrapping.heights array is populated.
fn ensure_line_heights(
  cm : Editor,
  line_view : LineView,
  rect : @js.Rect,
) -> Unit {
  let wrapping = cm.options.line_wrapping
  let cur_width = if wrapping { display_width(cm) } else { 0.0 }
  let measure = line_view.measure.unwrap()
  if measure.heights is None || (wrapping && measure.width != cur_width) {
    let heights = []
    measure.heights = Some(heights)
    if wrapping {
      measure.width = cur_width
      let fc = line_view.text.unwrap().first_child().unwrap()
      let n = fc.client_rect_count()
      for i in 0..<(n - 1) {
        let cur = fc.client_rect_at(i)
        let next = fc.client_rect_at(i + 1)
        if dabs(cur.bottom() - next.bottom()) > 2.0 {
          heights.push((cur.bottom() + next.top()) / 2.0 - rect.top())
        }
      }
    }
    heights.push(rect.bottom() - rect.top())
  }
}

///|
priv struct LineMapInfo {
  map : Array[LineMapItem]
  cache : Map[String, MeasureResult]
  before : Bool
}

///|
/// Find a line map and a measurement cache for the given line number.
fn map_from_line_view(
  line_view : LineView,
  line : Line,
  line_n : Int32,
) -> LineMapInfo {
  let measure = line_view.measure.unwrap()
  if physical_equal(line_view.line, line) {
    return { map: measure.map, cache: measure.cache, before: false, }
  }
  match line_view.rest {
    Some(rest) => {
      for i, l in rest {
        if physical_equal(l, line) {
          return {
            map: measure.maps[i],
            cache: measure.caches[i],
            before: false,
          }
        }
      }
      for i, l in rest {
        if line_no_(l) > line_n {
          return {
            map: measure.maps[i],
            cache: measure.caches[i],
            before: true,
          }
        }
      }
    }
    None => ()
  }
  { map: measure.map, cache: measure.cache, before: false, }
}

///|
/// Render a line into the hidden node display.externalMeasured.
fn update_external_measurement(cm : Editor, line : Line) -> LineView {
  let line = visual_line(line)
  let line_n = line_no_(line)
  let view = LineView::new(cm.doc, line, line_n)
  cm.display.external_measured = Some(view)
  view.line_n = line_n
  let built = build_line_content(cm, view)
  view.built = Some(built)
  view.text = Some(built.pre)
  ignore(remove_children_and_add(cm.display.line_measure, built.pre))
  view
}

///|
/// Get a box (in line-local coordinates) for a given character.
fn measure_char(cm : Editor, line : Line, ch : Int32, bias? : String) -> Coords {
  measure_char_prepared(cm, prepare_measure_for_line(cm, line), ch, bias?)
}

///|
/// Find a line view that corresponds to the given line number.
fn find_view_for_line(cm : Editor, line_n : Int32) -> LineView? {
  if line_n >= cm.display.view_from && line_n < cm.display.view_to {
    return Some(cm.display.view[find_view_index(cm, line_n)])
  }
  match cm.display.external_measured {
    Some(ext) =>
      if line_n >= ext.line_n && line_n < ext.line_n + ext.size {
        Some(ext)
      } else {
        None
      }
    None => None
  }
}

///|
priv struct PreparedMeasure {
  line : Line
  view : LineView
  mut rect : @js.Rect?
  map : Array[LineMapItem]
  cache : Map[String, MeasureResult]
  before : Bool
  mut has_heights : Bool
}

///|
fn prepare_measure_for_line(cm : Editor, line : Line) -> PreparedMeasure {
  let line_n = line_no_(line)
  let mut view = find_view_for_line(cm, line_n)
  match view {
    Some(v) =>
      if v.text is None {
        view = None
      } else if v.changes is Some(_) {
        update_line_for_changes(cm, v, line_n, get_dimensions(cm))
        match cm.cur_op {
          Some(op) => op.force_update = true
          None => ()
        }
      }
    None => ()
  }
  let view = match view {
    Some(v) => v
    None => update_external_measurement(cm, line)
  }
  let info = map_from_line_view(view, line, line_n)
  {
    line,
    view,
    rect: None,
    map: info.map,
    cache: info.cache,
    before: info.before,
    has_heights: false,
  }
}

///|
/// Given a prepared measurement object, measures the position of an actual
/// character (or fetches it from the cache).
fn measure_char_prepared(
  cm : Editor,
  prepared : PreparedMeasure,
  ch : Int32,
  bias? : String,
  var_height~ : Bool = false,
) -> Coords {
  let ch = if prepared.before { -1 } else { ch }
  let key = ch.to_string() + bias.unwrap_or("")
  let found = match prepared.cache.get(key) {
    Some(f) => f
    None => {
      if prepared.rect is None {
        prepared.rect = Some(
          prepared.view.text.unwrap().get_bounding_client_rect(),
        )
      }
      if !prepared.has_heights {
        ensure_line_heights(cm, prepared.view, prepared.rect.unwrap())
        prepared.has_heights = true
      }
      let found = measure_char_inner(cm, prepared, ch, bias)
      if !found.bogus {
        prepared.cache[key] = found
      }
      found
    }
  }
  Coords::new(
    found.left,
    found.right,
    if var_height {
      found.rtop
    } else {
      found.top
    },
    if var_height {
      found.rbottom
    } else {
      found.bottom
    },
  )
}

///|
priv struct NodeAndOffset {
  node : @js.Node
  start : Int32
  end : Int32
  collapse : String?
  cover_start : Int32
  cover_end : Int32
}

///|
fn node_and_offset_in_line_map(
  map : Array[LineMapItem],
  ch : Int32,
  bias : String?,
) -> NodeAndOffset {
  let mut node = map[0].node
  let mut start : Int32? = None
  let mut end = 0
  let mut collapse : String? = None
  let mut m_start = 0
  let mut m_end = 0
  // First, search the line map for the text node corresponding to, or
  // closest to, the target character.
  let mut i = 0
  while i < map.length() {
    m_start = map[i].start
    m_end = map[i].end
    if ch < m_start {
      start = Some(0)
      end = 1
      collapse = Some("left")
    } else if ch < m_end {
      start = Some(ch - m_start)
      end = ch - m_start + 1
    } else if i == map.length() - 1 || (ch == m_end && map[i + 1].start > ch) {
      end = m_end - m_start
      start = Some(end - 1)
      if ch >= m_end {
        collapse = Some("right")
      }
    }
    if start is Some(s) {
      node = map[i].node
      if m_start == m_end &&
        bias ==
        Some(if node.get_bool_prop("insertLeft") { "left" } else { "right" }) {
        collapse = bias
      }
      if bias == Some("left") && s == 0 {
        while i > 0 &&
              map[i - 1].start == map[i - 1].end &&
              map[i - 1].node.get_bool_prop("insertLeft") {
          i -= 1
          node = map[i].node
          collapse = Some("left")
        }
      }
      if bias == Some("right") && s == m_end - m_start {
        while i < map.length() - 1 &&
              map[i + 1].start == map[i + 1].end &&
              !map[i + 1].node.get_bool_prop("insertLeft") {
          i += 1
          node = map[i].node
          collapse = Some("right")
        }
      }
      break
    }
    i += 1
  }
  {
    node,
    start: start.unwrap_or(0),
    end,
    collapse,
    cover_start: m_start,
    cover_end: m_end,
  }
}

///|
priv struct RectD {
  left : Double
  right : Double
  top : Double
  bottom : Double
}

///|
fn rect_of(r : @js.Rect) -> RectD {
  if r.is_nullish() {
    { left: 0.0, right: 0.0, top: 0.0, bottom: 0.0, }
  } else {
    { left: r.left(), right: r.right(), top: r.top(), bottom: r.bottom(), }
  }
}

///|
fn get_useful_rect_range(r : @js.DomRange, bias : String?) -> RectD {
  let n = r.client_rect_count()
  let mut rect : RectD = { left: 0.0, right: 0.0, top: 0.0, bottom: 0.0, }
  if bias == Some("left") {
    for i in 0..<n {
      rect = rect_of(r.client_rect_at(i))
      if rect.left != rect.right {
        break
      }
    }
  } else {
    for i = n - 1; i >= 0; i = i - 1 {
      rect = rect_of(r.client_rect_at(i))
      if rect.left != rect.right {
        break
      }
    }
  }
  rect
}

///|
fn measure_char_inner(
  cm : Editor,
  prepared : PreparedMeasure,
  ch : Int32,
  bias : String?,
) -> MeasureResult {
  let place = node_and_offset_in_line_map(prepared.map, ch, bias)
  let node = place.node
  let mut start = place.start
  let mut end = place.end
  let mut collapse = place.collapse
  let mut bias = bias
  let mut rect : RectD = { left: 0.0, right: 0.0, top: 0.0, bottom: 0.0, }
  if node.node_type() == 3 {
    // If it is a text node, use a range to retrieve the coordinates.
    for _ in 0..<4 {
      // Retry a maximum of 4 times when nonsense rectangles are returned
      while start > 0 &&
            is_extending_char(
              char_at(prepared.line.text, place.cover_start + start),
            ) {
        start -= 1
      }
      while place.cover_start + end < place.cover_end &&
            is_extending_char(
              char_at(prepared.line.text, place.cover_start + end),
            ) {
        end += 1
      }
      rect = get_useful_rect_range(@js.range_on(node, start, end, node), bias)
      if rect.left != 0.0 || rect.right != 0.0 || start == 0 {
        break
      }
      end = start
      start = start - 1
      collapse = Some("right")
    }
  } else {
    // If it is a widget, simply get the box for the whole widget.
    if start > 0 {
      collapse = Some("right")
      bias = Some("right")
    }
    let n = node.client_rect_count()
    rect = if cm.options.line_wrapping && n > 1 {
      rect_of(
        node.client_rect_at(if bias == Some("right") { n - 1 } else { 0 }),
      )
    } else {
      rect_of(node.get_bounding_client_rect())
    }
  }
  let prect = prepared.rect.unwrap()
  let rtop = rect.top - prect.top()
  let rbot = rect.bottom - prect.top()
  let mid = (rtop + rbot) / 2.0
  let heights = prepared.view.measure.unwrap().heights.unwrap()
  let mut i = 0
  while i < heights.length() - 1 {
    if mid < heights[i] {
      break
    }
    i += 1
  }
  let top = if i != 0 { heights[i - 1] } else { 0.0 }
  let bot = heights[i]
  {
    left: (if collapse == Some("right") { rect.right } else { rect.left }) -
    prect.left(),
    right: (if collapse == Some("left") { rect.left } else { rect.right }) -
    prect.left(),
    top,
    bottom: bot,
    rtop: if cm.options.single_cursor_height_per_line {
      top
    } else {
      rtop
    },
    rbottom: if cm.options.single_cursor_height_per_line {
      bot
    } else {
      rbot
    },
    bogus: rect.left == 0.0 && rect.right == 0.0,
  }
}

///|
fn clear_line_measurement_cache_for(line_view : LineView) -> Unit {
  match line_view.measure {
    Some(m) => {
      m.cache = Map([])
      m.heights = None
      match line_view.rest {
        Some(rest) =>
          for i in 0..<rest.length() {
            if i < m.caches.length() {
              m.caches[i] = Map([])
            }
          }
        None => ()
      }
    }
    None => ()
  }
}

///|
fn clear_line_measurement_cache(cm : Editor) -> Unit {
  cm.display.external_measured = None
  ignore(remove_children(cm.display.line_measure))
  for v in cm.display.view {
    clear_line_measurement_cache_for(v)
  }
}

///|
fn clear_caches(cm : Editor) -> Unit {
  clear_line_measurement_cache(cm)
  cm.display.cached_char_width = None
  cm.display.cached_text_height = None
  cm.display.cached_padding_h = None
  if !cm.options.line_wrapping {
    cm.display.max_line_changed = true
  }
  cm.display.line_num_chars = None
}

///|
fn page_scroll_x(doc : @js.Node) -> Double {
  doc.default_view().page_x_offset()
}

///|
fn page_scroll_y(doc : @js.Node) -> Double {
  doc.default_view().page_y_offset()
}

///|
fn widget_top_height(line_obj : Line) -> Double {
  let mut height = 0.0
  match visual_line(line_obj).widgets {
    Some(ws) =>
      for w in ws {
        if w.above {
          height += widget_height(w)
        }
      }
    None => ()
  }
  height
}

///|
/// Converts a box from line-local coordinates into another coordinate
/// system. Context may be one of "line", "div" (display.lineDiv), "local"
/// (editor), "window", or "page".
fn into_coord_system(
  cm : Editor,
  line_obj : Line,
  rect : Coords,
  context : String,
  include_widgets~ : Bool = false,
) -> Coords {
  if !include_widgets {
    let height = widget_top_height(line_obj)
    rect.top += height
    rect.bottom += height
  }
  if context == "line" {
    return rect
  }
  let context = if context == "" { "local" } else { context }
  let mut y_off = height_at_line(line_obj)
  if context == "local" {
    y_off += padding_top(cm.display)
  } else {
    y_off -= cm.display.view_offset
  }
  if context == "page" || context == "window" {
    let l_off = cm.display.line_space.get_bounding_client_rect()
    y_off += l_off.top() +
      (if context == "window" { 0.0 } else { page_scroll_y(cm.owner_doc()) })
    let x_off = l_off.left() +
      (if context == "window" { 0.0 } else { page_scroll_x(cm.owner_doc()) })
    rect.left += x_off
    rect.right += x_off
  }
  rect.top += y_off
  rect.bottom += y_off
  rect
}

///|
/// Converts a box from "div" coords to another coordinate system.
fn from_coord_system(
  cm : Editor,
  left : Double,
  top : Double,
  context : String,
) -> (Double, Double) {
  if context == "div" {
    return (left, top)
  }
  let mut left = left
  let mut top = top
  // First move into "page" coordinate system
  if context == "page" {
    left -= page_scroll_x(cm.owner_doc())
    top -= page_scroll_y(cm.owner_doc())
  } else if context == "local" || context == "" {
    let local_box = cm.display.sizer.get_bounding_client_rect()
    left += local_box.left()
    top += local_box.top()
  }
  let line_space_box = cm.display.line_space.get_bounding_client_rect()
  (left - line_space_box.left(), top - line_space_box.top())
}

///|
fn char_coords(
  cm : Editor,
  pos : Pos,
  context : String,
  line_obj? : Line,
  bias? : String,
) -> Coords {
  let line_obj = match line_obj {
    Some(l) => l
    None => get_line(cm.doc, pos.line)
  }
  into_coord_system(
    cm,
    line_obj,
    measure_char(cm, line_obj, pos.ch, bias?),
    context,
  )
}

///|
/// Returns a box for a given cursor position, which may have an 'other'
/// property containing the position of the secondary cursor on a bidi
/// boundary.
fn cursor_coords(
  cm : Editor,
  pos : Pos,
  context : String,
  line_obj? : Line,
  prepared_measure? : PreparedMeasure,
  var_height~ : Bool = false,
) -> Coords {
  let line_obj = match line_obj {
    Some(l) => l
    None => get_line(cm.doc, pos.line)
  }
  let prepared_measure = match prepared_measure {
    Some(p) => p
    None => prepare_measure_for_line(cm, line_obj)
  }
  let get = (ch : Int32, right : Bool) => {
    let m = measure_char_prepared(
      cm,
      prepared_measure,
      ch,
      bias=if right { "right" } else { "left" },
      var_height~,
    )
    if right {
      m.left = m.right
    } else {
      m.right = m.left
    }
    into_coord_system(cm, line_obj, m, context)
  }
  let order = get_order(line_obj, cm.doc.direction)
  let mut ch = pos.ch
  let mut sticky = pos.sticky
  if ch >= line_obj.text.length() {
    ch = line_obj.text.length()
    sticky = Some(Before)
  } else if ch <= 0 {
    ch = 0
    sticky = Some(After)
  }
  guard order is Parts(order) else {
    get(
      if sticky == Some(Before) {
        ch - 1
      } else {
        ch
      },
      sticky == Some(Before),
    )
  }
  let get_bidi = (ch : Int32, part_pos : Int32, invert : Bool) => {
    let part = order[part_pos]
    let right = part.level == 1
    get(if invert { ch - 1 } else { ch }, right != invert)
  }
  let part_pos = get_bidi_part_at(order, ch, sticky).unwrap_or(0)
  let other = bidi_other.val
  let val = get_bidi(ch, part_pos, sticky == Some(Before))
  match other {
    Some(o) => val.other = Some(get_bidi(ch, o, sticky != Some(Before)))
    None => ()
  }
  val
}

///|
/// Used to cheaply estimate the coordinates for a position.
fn estimate_coords(cm : Editor, pos : Pos) -> Coords {
  let mut left = 0.0
  let pos = clip_pos(cm.doc, pos)
  if !cm.options.line_wrapping {
    left = char_width(cm.display) * pos.ch.to_double()
  }
  let line_obj = get_line(cm.doc, pos.line)
  let top = height_at_line(line_obj) + padding_top(cm.display)
  Coords::new(left, left, top, top + line_obj.height)
}

///|
fn pos_with_info(
  line : Int32,
  ch : Int32,
  sticky : Sticky?,
  outside : Int32,
  x_rel : Double,
) -> Pos {
  let pos = Pos::new(line, ch, sticky?)
  pos.x_rel = x_rel
  pos.outside = outside
  pos
}

///|
/// Compute the character position closest to the given coordinates. Input
/// must be lineSpace-local ("div" coordinate system).
fn coords_char(cm : Editor, x : Double, y : Double) -> Pos {
  let doc = cm.doc
  let y = y + cm.display.view_offset
  if y < 0.0 {
    return pos_with_info(doc.first, 0, None, -1, -1.0)
  }
  let mut line_n = line_at_height(doc, y)
  let last = doc.first + doc.size() - 1
  if line_n > last {
    return pos_with_info(
      doc.first + doc.size() - 1,
      get_line(doc, last).text.length(),
      None,
      1,
      1.0,
    )
  }
  let x = if x < 0.0 { 0.0 } else { x }
  let mut line_obj = get_line(doc, line_n)
  while true {
    let found = coords_char_inner(cm, line_obj, line_n, x, y)
    let collapsed = collapsed_span_around(
      line_obj,
      found.ch + (if found.x_rel > 0.0 || found.outside > 0 { 1 } else { 0 }),
    )
    guard collapsed is Some(collapsed) else { return found }
    let range_end = collapsed.find_side(1).unwrap()
    if range_end.line == line_n {
      return range_end
    }
    line_n = range_end.line
    line_obj = get_line(doc, line_n)
  }
  abort("unreachable")
}

///|
fn wrapped_line_extent(
  cm : Editor,
  line_obj : Line,
  prepared_measure : PreparedMeasure,
  y : Double,
) -> (Int32, Int32) {
  let y = y - widget_top_height(line_obj)
  let end = line_obj.text.length()
  let begin = find_first(
    ch => measure_char_prepared(cm, prepared_measure, ch - 1).bottom <= y,
    end,
    0,
  )
  let end = find_first(
    ch => measure_char_prepared(cm, prepared_measure, ch).top > y,
    begin,
    end,
  )
  (begin, end)
}

///|
fn wrapped_line_extent_char(
  cm : Editor,
  line_obj : Line,
  prepared_measure : PreparedMeasure?,
  target : Int32,
) -> (Int32, Int32) {
  let pm = match prepared_measure {
    Some(p) => p
    None => prepare_measure_for_line(cm, line_obj)
  }
  let target_top = into_coord_system(
      cm,
      line_obj,
      measure_char_prepared(cm, pm, target),
      "line",
    ).top
  wrapped_line_extent(cm, line_obj, pm, target_top)
}

///|
/// Returns true if the given side of a box is after the given coordinates,
/// in top-to-bottom, left-to-right order.
fn box_is_after(b : Coords, x : Double, y : Double, left : Bool) -> Bool {
  if b.bottom <= y {
    false
  } else if b.top > y {
    true
  } else {
    (if left { b.left } else { b.right }) > x
  }
}

///|
fn coords_char_inner(
  cm : Editor,
  line_obj : Line,
  line_no : Int32,
  x : Double,
  y : Double,
) -> Pos {
  // Move y into line-local coordinate space
  let y = y - height_at_line(line_obj)
  let prepared_measure = prepare_measure_for_line(cm, line_obj)
  // When directly calling `measureCharPrepared`, we have to adjust for the
  // widgets at this line.
  let widget_height = widget_top_height(line_obj)
  let mut begin = 0
  let mut end = line_obj.text.length()
  let mut ltr = true
  let order = get_order(line_obj, cm.doc.direction)
  // If the line isn't plain left-to-right text, first figure out which bidi
  // section the coordinates fall into.
  match order {
    Parts(order) => {
      let part = if cm.options.line_wrapping {
        coords_bidi_part_wrapped(
          cm, line_obj, line_no, prepared_measure, order, x, y,
        )
      } else {
        coords_bidi_part(cm, line_obj, line_no, prepared_measure, order, x, y)
      }
      ltr = part.level != 1
      // The awkward -1 offsets are needed because findFirst (called on
      // these below) will treat its first bound as inclusive, second as
      // exclusive, but we want to actually address the characters in the
      // part's range
      begin = if ltr { part.from } else { part.to - 1 }
      end = if ltr { part.to } else { part.from - 1 }
    }
    _ => ()
  }

  // A binary search to find the first character whose bounding box starts
  // after the coordinates. If we run across any whose box wrap the
  // coordinates, store that.
  let mut ch_around : Int32? = None
  let mut box_around : Coords? = None
  let mut ch = find_first(
    ch => {
      let b = measure_char_prepared(cm, prepared_measure, ch)
      b.top += widget_height
      b.bottom += widget_height
      if !box_is_after(b, x, y, false) {
        return false
      }
      if b.top <= y && b.left <= x {
        ch_around = Some(ch)
        box_around = Some(b)
      }
      true
    },
    begin,
    end,
  )
  let mut base_x = 0.0
  let mut sticky = After
  let mut outside = 0
  // If a box around the coordinates was found, use that
  match (box_around, ch_around) {
    (Some(ba), Some(ca)) => {
      // Distinguish coordinates nearer to the left or right side of the box
      let at_left = x - ba.left < ba.right - x
      let at_start = at_left == ltr
      ch = ca + (if at_start { 0 } else { 1 })
      sticky = if at_start { After } else { Before }
      base_x = if at_left { ba.left } else { ba.right }
    }
    _ => {
      // (Adjust for extended bound, if necessary.)
      if !ltr && (ch == end || ch == begin) {
        ch += 1
      }
      // To determine which side to associate with, get the box to the left
      // of the character and compare it's vertical position to the
      // coordinates
      sticky = if ch == 0 {
        After
      } else if ch == line_obj.text.length() {
        Before
      } else if (
          measure_char_prepared(
            cm,
            prepared_measure,
            ch - (if ltr { 1 } else { 0 }),
          ).bottom +
          widget_height <=
          y
        ) ==
        ltr {
        After
      } else {
        Before
      }
      // Now get accurate coordinates for this place, in order to get a
      // base X position
      let coords = cursor_coords(
        cm,
        Pos::new(line_no, ch, sticky~),
        "line",
        line_obj~,
        prepared_measure~,
      )
      base_x = coords.left
      outside = if y < coords.top {
        -1
      } else if y >= coords.bottom {
        1
      } else {
        0
      }
    }
  }
  let ch = skip_extending_chars(line_obj.text, ch, 1)
  pos_with_info(line_no, ch, Some(sticky), outside, x - base_x)
}

///|
fn coords_bidi_part(
  cm : Editor,
  line_obj : Line,
  line_no : Int32,
  prepared_measure : PreparedMeasure,
  order : Array[BidiSpan],
  x : Double,
  y : Double,
) -> BidiSpan {
  // Bidi parts are sorted left-to-right, and in a non-line-wrapping
  // situation, we can take this ordering to correspond to the visual
  // ordering. This finds the first part whose end is after the given
  // coordinates.
  let index = find_first(
    i => {
      let part = order[i]
      let ltr = part.level != 1
      box_is_after(
        cursor_coords(
          cm,
          Pos::new(
            line_no,
            if ltr {
              part.to
            } else {
              part.from
            },
            sticky=if ltr { Before } else { After },
          ),
          "line",
          line_obj~,
          prepared_measure~,
        ),
        x,
        y,
        true,
      )
    },
    0,
    order.length() - 1,
  )
  let mut part = order[index]
  // If this isn't the first part, the part's start is also after the
  // coordinates, and the coordinates aren't on the same line as that start,
  // move one part back.
  if index > 0 {
    let ltr = part.level != 1
    let start = cursor_coords(
      cm,
      Pos::new(
        line_no,
        if ltr {
          part.from
        } else {
          part.to
        },
        sticky=if ltr { After } else { Before },
      ),
      "line",
      line_obj~,
      prepared_measure~,
    )
    if box_is_after(start, x, y, true) && start.top > y {
      part = order[index - 1]
    }
  }
  part
}

///|
let space_char_re : @js.RegExp = @js.RegExp::new("\\s")

///|
fn coords_bidi_part_wrapped(
  cm : Editor,
  line_obj : Line,
  _line_no : Int32,
  prepared_measure : PreparedMeasure,
  order : Array[BidiSpan],
  x : Double,
  y : Double,
) -> BidiSpan {
  // In a wrapped line, rtl text on wrapping boundaries can do things that
  // don't correspond to the ordering in our `order` array at all, so we
  // first find the extent of the wrapped line, and then do a flat search.
  let (begin, end) = wrapped_line_extent(cm, line_obj, prepared_measure, y)
  let mut end = end
  if space_char_re.matches(char_at(line_obj.text, end - 1)) {
    end -= 1
  }
  let mut part : BidiSpan? = None
  let mut closest_dist = 0.0
  for p in order {
    if p.from >= end || p.to <= begin {
      continue
    }
    let ltr = p.level != 1
    let end_x = measure_char_prepared(
        cm,
        prepared_measure,
        if ltr {
          imin(end, p.to) - 1
        } else {
          imax(begin, p.from)
        },
      ).right
    // Weigh against spans ending before this, so that they are only picked
    // if nothing ends after
    let dist = if end_x < x { x - end_x + 1.0e9 } else { end_x - x }
    if part is None || closest_dist > dist {
      part = Some(p)
      closest_dist = dist
    }
  }
  let mut part = match part {
    Some(p) => p
    None => lst(order)
  }
  // Clip the part to the wrapped line.
  if part.from < begin {
    part = { from: begin, to: part.to, level: part.level, }
  }
  if part.to > end {
    part = { from: part.from, to: end, level: part.level, }
  }
  part
}

///|
let measure_text : Ref[@js.Node?] = { val: None, }

///|
/// Compute the default text height.
fn text_height(display : Display) -> Double {
  match display.cached_text_height {
    Some(h) => return h
    None => ()
  }
  let mt = match measure_text.val {
    Some(m) => m
    None => {
      let m = elt("pre", class_name="CodeMirror-line-like")
      // Measure a bunch of lines, for browsers that compute fractional
      // heights.
      for _ in 0..<49 {
        ignore(m.append_child(text_node("x")))
        ignore(m.append_child(elt("br")))
      }
      ignore(m.append_child(text_node("x")))
      measure_text.val = Some(m)
      m
    }
  }
  ignore(remove_children_and_add(display.measure, mt))
  let height = mt.offset_height() / 50.0
  if height > 3.0 {
    display.cached_text_height = Some(height)
  }
  ignore(remove_children(display.measure))
  if height == 0.0 {
    1.0
  } else {
    height
  }
}

///|
/// Compute the default character width.
fn char_width(display : Display) -> Double {
  match display.cached_char_width {
    Some(w) => return w
    None => ()
  }
  let anchor = elt("span", text="xxxxxxxxxx")
  let pre = elt("pre", children=[anchor], class_name="CodeMirror-line-like")
  ignore(remove_children_and_add(display.measure, pre))
  let rect = anchor.get_bounding_client_rect()
  let width = (rect.right() - rect.left()) / 10.0
  if width > 2.0 {
    display.cached_char_width = Some(width)
  }
  if width == 0.0 {
    10.0
  } else {
    width
  }
}

///|
extern "js" fn client_left(n : @js.Node) -> Double = "(n) => n.clientLeft"

///|
/// Do a bulk-read of the DOM positions and sizes needed to draw the view.
fn get_dimensions(cm : Editor) -> Dimensions {
  let d = cm.display
  let left = Map([])
  let width = Map([])
  let gutter_left = client_left(d.gutters)
  let mut n = d.gutters.first_child()
  let mut i = 0
  while n is Some(node) {
    if i < d.gutter_specs.length() {
      let id = d.gutter_specs[i].class_name
      left[id] = node.offset_left() + client_left(node) + gutter_left
      width[id] = node.client_width()
    }
    n = node.next_sibling()
    i += 1
  }
  {
    fixed_pos: compensate_for_h_scroll(d),
    gutter_total_width: d.gutters.offset_width(),
    gutter_left: left,
    gutter_width: width,
    wrapper_width: d.wrapper.client_width(),
  }
}

///|
/// Computes display.scroller.scrollLeft + display.gutters.offsetWidth, but
/// using getBoundingClientRect to get a sub-pixel-accurate result.
fn compensate_for_h_scroll(display : Display) -> Double {
  display.scroller.get_bounding_client_rect().left() -
  display.sizer.get_bounding_client_rect().left()
}

///|
/// Returns a function that estimates the height of a line, to use as first
/// approximation until the line becomes visible.
fn estimate_height(cm : Editor) -> (Line) -> Double {
  let th = text_height(cm.display)
  let wrapping = cm.options.line_wrapping
  let per_line = if wrapping {
    dmax(5.0, cm.display.scroller.client_width() / char_width(cm.display) - 3.0)
  } else {
    0.0
  }
  line => {
    if line_is_hidden(cm.doc, line) {
      return 0.0
    }
    let mut widgets_height = 0.0
    match line.widgets {
      Some(ws) =>
        for w in ws {
          match w.height {
            Some(h) => widgets_height += h
            None => ()
          }
        }
      None => ()
    }
    if wrapping {
      let n = math_ceil(line.text.length().to_double() / per_line)
      widgets_height + (if n == 0.0 { 1.0 } else { n }) * th
    } else {
      widgets_height + th
    }
  }
}

///|
fn estimate_line_heights(cm : Editor) -> Unit {
  let doc = cm.doc
  let est = estimate_height(cm)
  doc.iter_all(line => {
    let est_height = est(line)
    if est_height != line.height {
      update_line_height(line, est_height)
    }
    false
  })
}

///|
/// Given a mouse event, find the corresponding position. If liberal is
/// false, it checks whether a gutter or scrollbar was clicked, and returns
/// None if it was.
fn pos_from_mouse(
  cm : Editor,
  e : @js.Event,
  liberal~ : Bool = false,
  for_rect~ : Bool = false,
) -> Pos? {
  let display = cm.display
  if !liberal &&
    e.has_target() &&
    e.target().get_attribute("cm-not-content") == Some("true") {
    return None
  }
  if !e.has_client_x() {
    return None
  }
  let space = display.line_space.get_bounding_client_rect()
  let x = e.client_x() - space.left()
  let y = e.client_y() - space.top()
  let mut coords = coords_char(cm, x, y)
  if for_rect && coords.x_rel > 0.0 {
    let line = get_line(cm.doc, coords.line).text
    if line.length() == coords.ch {
      let col_diff = @mode.count_column(
          line,
          end=line.length(),
          cm.options.tab_size,
        ) -
        line.length()
      coords = Pos::new(
        coords.line,
        imax(
          0,
          math_round((x - padding_h(cm.display).0) / char_width(cm.display)).to_int() -
          col_diff,
        ),
      )
    }
  }
  Some(coords)
}

///|
/// Find the view element corresponding to a given line. Returns -1 when the
/// line isn't visible.
fn find_view_index(cm : Editor, n : Int32) -> Int32 {
  if n >= cm.display.view_to {
    return -1
  }
  let mut n = n - cm.display.view_from
  if n < 0 {
    return -1
  }
  let view = cm.display.view
  for i, v in view {
    n -= v.size
    if n < 0 {
      return i
    }
  }
  -1
}
