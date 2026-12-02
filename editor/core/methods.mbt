// The publicly visible Editor API.

///|
fn[T] Editor::op(self : Editor, f : () -> T) -> T {
  run_in_op(self, f)
}

///|
pub fn Editor::focus(self : Editor) -> Unit {
  self.win().focus()
  self.display.input.focus()
}

///|
pub fn Editor::get_doc(self : Editor) -> Doc {
  self.doc
}

///|
pub fn Editor::id(self : Editor) -> Int32 {
  self.id
}

///|
pub fn Editor::options(self : Editor) -> Options {
  self.options
}

///|
pub fn Editor::state(self : Editor) -> EditorState {
  self.state
}

///|
pub fn Editor::display(self : Editor) -> Display {
  self.display
}

///|
pub fn Editor::cur_op(self : Editor) -> Operation? {
  self.cur_op
}

///|
pub fn Editor::add_key_map(
  self : Editor,
  map : KeyMap[Editor],
  bottom~ : Bool = false,
) -> Unit {
  if bottom {
    self.state.key_maps.push(map)
  } else {
    self.state.key_maps.insert(0, map)
  }
}

///|
pub fn Editor::add_key_map_named(
  self : Editor,
  name : String,
  bottom~ : Bool = false,
) -> Unit {
  match get_key_map_by_name(name) {
    Some(m) => self.add_key_map(m, bottom~)
    None => ()
  }
}

///|
pub fn Editor::remove_key_map(self : Editor, map : KeyMap[Editor]) -> Bool {
  let maps = self.state.key_maps
  for i, m in maps {
    if physical_equal(m, map) {
      maps.remove(i) |> ignore
      return true
    }
  }
  false
}

///|
pub fn Editor::remove_key_map_named(self : Editor, name : String) -> Bool {
  let maps = self.state.key_maps
  for i, m in maps {
    if m.name == Some(name) {
      maps.remove(i) |> ignore
      return true
    }
  }
  false
}

///|
/// Add a highlighting overlay. Overlays must be stateless.
pub fn Editor::add_overlay(
  self : Editor,
  mode : @mode.Mode,
  is_opaque~ : Bool = false,
  priority~ : Int32 = 0,
) -> Unit {
  self.op(() => {
    let overlays = self.state.overlays
    let mut pos = 0
    while pos < overlays.length() && overlays[pos].priority <= priority {
      pos += 1
    }
    overlays.insert(pos, {
      mode,
      spec_name: Some(mode.name),
      is_opaque,
      priority,
    })
    self.state.mode_gen += 1
    reg_change(self)
  })
}

///|
pub fn Editor::remove_overlay(self : Editor, mode : @mode.Mode) -> Unit {
  self.op(() => {
    let overlays = self.state.overlays
    for i, o in overlays {
      if physical_equal(o.mode, mode) {
        overlays.remove(i) |> ignore
        self.state.mode_gen += 1
        reg_change(self)
        return
      }
    }
  })
}

///|
pub fn Editor::remove_overlay_named(self : Editor, name : String) -> Unit {
  self.op(() => {
    let overlays = self.state.overlays
    for i, o in overlays {
      if o.spec_name == Some(name) {
        overlays.remove(i) |> ignore
        self.state.mode_gen += 1
        reg_change(self)
        return
      }
    }
  })
}

///|
/// Indent a line. `dir` is "smart", "prev", "add", "subtract" or a number
/// string; it defaults to smart (or prev when smartIndent is off).
pub fn Editor::indent_line(
  self : Editor,
  n : Int32,
  dir? : String,
  aggressive~ : Bool = false,
) -> Unit {
  self.op(() => {
    let dir = match dir {
      Some(d) => d
      None => if self.options.smart_indent { "smart" } else { "prev" }
    }
    if is_line(self.doc, n) {
      ignore(indent_line(self, n, dir, aggressive~))
    }
  })
}

///|
pub fn Editor::indent_selection(self : Editor, how : String) -> Unit {
  self.op(() => {
    let ranges = self.doc.sel.ranges
    let mut end = -1
    for i, range in ranges {
      if !range.empty() {
        let from = range.from()
        let to = range.to()
        let start = imax(end, from.line)
        end = imin(
            self.doc.last_line(),
            to.line - (if to.ch != 0 { 0 } else { 1 }),
          ) +
          1
        for j in start..<end {
          ignore(indent_line(self, j, how))
        }
        let new_ranges = self.doc.sel.ranges
        if from.ch == 0 &&
          ranges.length() == new_ranges.length() &&
          new_ranges[i].from().ch > 0 {
          replace_one_selection(
            self.doc,
            i,
            Range::new(from, new_ranges[i].to()),
            scroll=false,
          )
        }
      } else if range.head.line > end {
        ignore(indent_line(self, range.head.line, how, aggressive=true))
        end = range.head.line
        if i == self.doc.sel.prim_index {
          ensure_cursor_visible(self)
        }
      }
    }
  })
}

///|
/// Fetch the parser token for a given character.
pub fn Editor::get_token_at(
  self : Editor,
  pos : Pos,
  precise~ : Bool = false,
) -> Token {
  take_token(self.doc, highlight_config(self), pos, precise)
}

///|
pub fn Editor::get_line_tokens(
  self : Editor,
  line : Int32,
  precise~ : Bool = false,
) -> Array[Token] {
  take_tokens(self.doc, highlight_config(self), line, precise)
}

///|
pub fn Editor::get_token_type_at(self : Editor, pos : Pos) -> String? {
  let pos = clip_pos(self.doc, pos)
  let styles = get_line_styles(
    self.doc,
    highlight_config(self),
    get_line(self.doc, pos.line),
    None,
  )
  let mut before = 0
  let mut after = styles.ends.length()
  let ch = pos.ch
  let mut ty : String? = None
  if ch == 0 {
    ty = if styles.styles.length() > 0 { styles.styles[0] } else { None }
  } else {
    while true {
      let mid = (before + after) >> 1
      if (if mid != 0 { styles.ends[mid - 1] } else { 0 }) >= ch {
        after = mid
      } else if styles.ends[mid] < ch {
        before = mid + 1
      } else {
        ty = styles.styles[mid]
        break
      }
    }
  }
  match ty {
    None => None
    Some(t) => {
      let cut = index_of(t, "overlay ")
      if cut < 0 {
        Some(t)
      } else if cut == 0 {
        None
      } else {
        Some(slice(t, 0, end=cut - 1))
      }
    }
  }
}

///|
pub fn Editor::get_mode_at(self : Editor, pos : Pos) -> @mode.Mode {
  let mode = self.doc.mode
  if !mode.has_inner_mode {
    return mode
  }
  @mode.inner_mode(mode, self.get_token_at(pos).state).0
}

// ---- Helpers --------------------------------------------------------------

///|
priv struct HelperRegistry {
  global : Array[((@mode.Mode, Editor) -> Bool, @js.JsVal)]
}

///|
let helpers : Map[String, HelperRegistry] = Map([])

///|
/// Register a helper value (e.g. a fold function) under a type and name.
/// Values are stored type-erased; wrap them with `@js.JsVal::wrap`.
pub fn register_helper(ty : String, name : String, value : @js.JsVal) -> Unit {
  @mode.register_helper(ty, name, value)
  if !helpers.contains(ty) {
    helpers[ty] = { global: [], }
  }
}

///|
pub fn register_global_helper(
  ty : String,
  name : String,
  predicate : (@mode.Mode, Editor) -> Bool,
  value : @js.JsVal,
) -> Unit {
  register_helper(ty, name, value)
  helpers[ty].global.push((predicate, value))
}

///|
pub fn get_registered_helper(ty : String, name : String) -> @js.JsVal? {
  @mode.get_named_helper(ty, name)
}

///|
pub fn Editor::get_helpers(
  self : Editor,
  pos : Pos,
  ty : String,
) -> Array[@js.JsVal] {
  let found = []
  if !@mode.has_helper_type(ty) {
    return found
  }
  let help = helpers.get(ty).unwrap_or({ global: [], })
  let named = (n : String) => @mode.get_named_helper(ty, n)
  let mode = self.get_mode_at(pos)
  match mode.props.get(ty) {
    Some(String(name)) =>
      match named(name) {
        Some(v) => found.push(v)
        None => ()
      }
    Some(Array(names)) =>
      for n in names {
        if n is String(name) && named(name) is Some(v) {
          found.push(v)
        }
      }
    _ => {
      let by_helper_type = match mode.helper_type {
        Some(h) => named(h)
        None => None
      }
      match by_helper_type {
        Some(v) => found.push(v)
        None =>
          match named(mode.name) {
            Some(v) => found.push(v)
            None => ()
          }
      }
    }
  }
  for g in help.global {
    if (g.0)(mode, self) && !found.iter().any(v => v.strict_eq(g.1)) {
      found.push(g.1)
    }
  }
  found
}

///|
pub fn Editor::get_helper(self : Editor, pos : Pos, ty : String) -> @js.JsVal? {
  self.get_helpers(pos, ty).get(0)
}

///|
pub fn Editor::get_state_after(
  self : Editor,
  line? : Int32,
  precise~ : Bool = false,
) -> &@mode.ModeState {
  let doc = self.doc
  let line = clip_line(doc, line.unwrap_or(doc.first + doc.size() - 1))
  state_before(doc, highlight_config(self), line + 1, precise~)
}

///|
/// Coordinates of the cursor (or `pos`). `mode` is "page" (default),
/// "window", "local", or "div".
pub fn Editor::cursor_coords(
  self : Editor,
  pos? : Pos,
  start? : Bool,
  mode~ : String = "page",
) -> Coords {
  let range = self.doc.sel.primary()
  let p = match pos {
    Some(p) => clip_pos(self.doc, p)
    None =>
      match start {
        None => range.head
        Some(true) => range.from()
        Some(false) => range.to()
      }
  }
  cursor_coords(self, p, mode)
}

///|
pub fn Editor::char_coords(
  self : Editor,
  pos : Pos,
  mode~ : String = "page",
) -> Coords {
  char_coords(self, clip_pos(self.doc, pos), mode)
}

///|
pub fn Editor::coords_char(
  self : Editor,
  left : Double,
  top : Double,
  mode~ : String = "page",
) -> Pos {
  let (l, t) = from_coord_system(self, left, top, mode)
  coords_char(self, l, t)
}

///|
pub fn Editor::line_at_height(
  self : Editor,
  height : Double,
  mode~ : String = "page",
) -> Int32 {
  let (_, h) = from_coord_system(self, 0.0, height, mode)
  line_at_height(self.doc, h + self.display.view_offset)
}

///|
pub fn Editor::height_at_line(
  self : Editor,
  line : LineRef,
  mode~ : String = "page",
  include_widgets~ : Bool = false,
) -> Double {
  let mut end = false
  let line_obj = match line {
    Num(n) => {
      let last = self.doc.first + self.doc.size() - 1
      let n = if n < self.doc.first {
        self.doc.first
      } else if n > last {
        end = true
        last
      } else {
        n
      }
      get_line(self.doc, n)
    }
    Handle(l) => l
  }
  into_coord_system(
    self,
    line_obj,
    Coords::new(0.0, 0.0, 0.0, 0.0),
    mode,
    include_widgets=include_widgets || end,
  ).top +
  (if end { self.doc.height() - height_at_line(line_obj) } else { 0.0 })
}

///|
pub fn Editor::default_text_height(self : Editor) -> Double {
  text_height(self.display)
}

///|
pub fn Editor::default_char_width(self : Editor) -> Double {
  char_width(self.display)
}

///|
/// The currently rendered range: (from, to).
pub fn Editor::get_viewport(self : Editor) -> (Int32, Int32) {
  (self.display.view_from, self.display.view_to)
}

///|
/// Place a DOM node at a position in the editor. `vert` is "over", "above",
/// "near" or "" (below); `horiz` is "left", "right", "middle" or "".
pub fn Editor::add_widget(
  self : Editor,
  pos : Pos,
  node : @js.Node,
  scroll~ : Bool = false,
  vert~ : String = "",
  horiz~ : String = "",
) -> Unit {
  let display = self.display
  let pos = cursor_coords(self, clip_pos(self.doc, pos), "")
  let mut top = pos.bottom
  let mut left = pos.left
  node.set_style("position", "absolute")
  node.set_attribute("cm-ignore-events", "true")
  self.display.input.set_uneditable(node)
  ignore(display.sizer.append_child(node))
  if vert == "over" {
    top = pos.top
  } else if vert == "above" || vert == "near" {
    let vspace = dmax(display.wrapper.client_height(), self.doc.height())
    let hspace = dmax(
      display.sizer.client_width(),
      display.line_space.client_width(),
    )
    // Default to positioning above (if specified and possible); otherwise
    // default to positioning below
    if (vert == "above" || pos.bottom + node.offset_height() > vspace) &&
      pos.top > node.offset_height() {
      top = pos.top - node.offset_height()
    } else if pos.bottom + node.offset_height() <= vspace {
      top = pos.bottom
    }
    if left + node.offset_width() > hspace {
      left = hspace - node.offset_width()
    }
  }
  node.set_style("top", px(top))
  node.set_style("left", "")
  node.set_style("right", "")
  if horiz == "right" {
    left = display.sizer.client_width() - node.offset_width()
    node.set_style("right", "0px")
  } else {
    if horiz == "left" {
      left = 0.0
    } else if horiz == "middle" {
      left = (display.sizer.client_width() - node.offset_width()) / 2.0
    }
    node.set_style("left", px(left))
  }
  if scroll {
    scroll_into_view_coords(
      self,
      Coords::new(
        left,
        left + node.offset_width(),
        top,
        top + node.offset_height(),
      ),
    )
  }
}

///|
pub fn Editor::trigger_on_key_down(self : Editor, e : @js.Event) -> Unit {
  self.op(() => on_key_down(self, e))
}

///|
pub fn Editor::trigger_on_key_press(self : Editor, e : @js.Event) -> Unit {
  self.op(() => on_key_press(self, e))
}

///|
pub fn Editor::trigger_on_key_up(self : Editor, e : @js.Event) -> Unit {
  on_key_up(self, e)
}

///|
pub fn Editor::trigger_on_mouse_down(self : Editor, e : @js.Event) -> Unit {
  self.op(() => on_mouse_down(self, e))
}

///|
/// Run a named command. Raises `Pass` if the command passes.
pub fn Editor::exec_command(self : Editor, cmd : String) -> Unit raise {
  match find_command(cmd) {
    Some(f) => f(self)
    None => ()
  }
}

///|
/// Run a named command, ignoring a `Pass`.
pub fn Editor::run_command(self : Editor, cmd : String) -> Unit {
  self.exec_command(cmd) catch {
    _ => ()
  }
}

///|
pub fn Editor::trigger_electric(self : Editor, text : String) -> Unit {
  self.op(() => trigger_electric(self, text))
}

///|
pub fn Editor::toggle_overwrite(self : Editor, value? : Bool) -> Unit {
  match value {
    Some(v) => if v == self.state.overwrite { return }
    None => ()
  }
  self.state.overwrite = !self.state.overwrite
  if self.state.overwrite {
    add_class(self.display.cursor_div, "CodeMirror-overwrite")
  } else {
    rm_class(self.display.cursor_div, "CodeMirror-overwrite")
  }
  self.emitter.signal("overwriteToggle", [
    Ed(self),
    BoolArg(self.state.overwrite),
  ])
}

///|
pub fn Editor::has_focus(self : Editor) -> Bool {
  match active_elt(self.root()) {
    Some(a) => self.display.input.get_field() == a
    None => false
  }
}

///|
pub fn Editor::is_read_only(self : Editor) -> Bool {
  self.options.read_only != "false" || self.doc.cant_edit
}

///|
pub fn Editor::scroll_to(self : Editor, x? : Double, y? : Double) -> Unit {
  self.op(() => scroll_to_coords(self, x, y))
}

///|
#derive(Debug)
pub struct ScrollInfo {
  left : Double
  top : Double
  height : Double
  width : Double
  client_height : Double
  client_width : Double
}

///|
pub fn Editor::get_scroll_info(self : Editor) -> ScrollInfo {
  let scroller = self.display.scroller
  {
    left: scroller.scroll_left(),
    top: scroller.scroll_top(),
    height: scroller.scroll_height() -
    scroll_gap(self) -
    self.display.bar_height,
    width: scroller.scroll_width() - scroll_gap(self) - self.display.bar_width,
    client_height: display_height(self),
    client_width: display_width(self),
  }
}

///|
/// Scroll the cursor (or a range) into view.
pub fn Editor::scroll_into_view(
  self : Editor,
  pos? : Pos,
  margin? : Double,
) -> Unit {
  self.op(() => {
    let (from, margin) = match pos {
      None =>
        (
          self.doc.sel.primary().head,
          margin.unwrap_or(self.options.cursor_scroll_margin),
        )
      Some(p) => (p, margin.unwrap_or(0.0))
    }
    scroll_to_range(self, { from, to: from, margin, })
  })
}

///|
pub fn Editor::scroll_range_into_view(
  self : Editor,
  from : Pos,
  to : Pos,
  margin~ : Double = 0.0,
) -> Unit {
  self.op(() => scroll_to_range(self, { from, to, margin, }))
}

///|
pub fn Editor::scroll_coords_into_view(
  self : Editor,
  rect : Coords,
  margin~ : Double = 0.0,
) -> Unit {
  self.op(() => scroll_to_coords_range(self, rect, rect, margin))
}

///|
let digits_re : @js.RegExp = @js.RegExp::new("^\\d+$")

///|
fn interpret_size(v : String) -> String {
  if digits_re.matches(v) {
    v + "px"
  } else {
    v
  }
}

///|
/// Programmatically set the size of the editor (CSS values or pixel
/// numbers as strings).
pub fn Editor::set_size(
  self : Editor,
  width? : String,
  height? : String,
) -> Unit {
  self.op(() => {
    match width {
      Some(w) => self.display.wrapper.set_style("width", interpret_size(w))
      None => ()
    }
    match height {
      Some(h) => self.display.wrapper.set_style("height", interpret_size(h))
      None => ()
    }
    if self.options.line_wrapping {
      clear_line_measurement_cache(self)
    }
    let mut line_no = self.display.view_from
    self.doc.iter_range(line_no, self.display.view_to, line => {
      match line.widgets {
        Some(ws) =>
          for w in ws {
            if w.no_h_scroll {
              reg_line_change(self, line_no, "widget")
              break
            }
          }
        None => ()
      }
      line_no += 1
      false
    })
    self.cur_op.unwrap().force_update = true
    self.emitter.signal("refresh", [Ed(self)])
  })
}

///|
pub fn Editor::operation(self : Editor, f : () -> Unit) -> Unit {
  run_in_op(self, f)
}

///|
pub fn Editor::start_operation(self : Editor) -> Unit {
  start_operation(self)
}

///|
pub fn Editor::end_operation(self : Editor) -> Unit {
  end_operation(self)
}

///|
pub fn Editor::refresh(self : Editor) -> Unit {
  self.op(() => {
    let old_height = self.display.cached_text_height
    reg_change(self)
    self.cur_op.unwrap().force_update = true
    clear_caches(self)
    scroll_to_coords(
      self,
      Some(self.doc.scroll_left),
      Some(self.doc.scroll_top),
    )
    update_gutter_space(self.display)
    if (match old_height {
        None => true
        Some(h) => dabs(h - text_height(self.display)) > 0.5
      }) ||
      self.options.line_wrapping {
      estimate_line_heights(self)
    }
    self.emitter.signal("refresh", [Ed(self)])
  })
}

///|
/// Attach a different document to the editor. Returns the old document.
pub fn Editor::swap_doc(self : Editor, doc : Doc) -> Doc {
  self.op(() => {
    let old = self.doc
    old.detach_host()
    set_doc_editor(old, None)
    // Cancel the current text selection if any (#5821)
    match self.state.selecting_text {
      Some(f) => f(None)
      None => ()
    }
    attach_doc(self, doc)
    clear_caches(self)
    self.display.input.reset(false)
    scroll_to_coords(self, Some(doc.scroll_left), Some(doc.scroll_top))
    self.cur_op.unwrap().force_scroll = true
    signal_later(self.emitter, "swapDoc", [Ed(self), DocArg(old)])
    old
  })
}

///|
pub fn Editor::phrase(self : Editor, text : String) -> String {
  match self.options.phrases {
    Some(p) => p.get(text).unwrap_or(text)
    None => text
  }
}

///|
pub fn Editor::get_input_field(self : Editor) -> @js.Node {
  self.display.input.get_field()
}

///|
pub fn Editor::get_wrapper_element(self : Editor) -> @js.Node {
  self.display.wrapper
}

///|
pub fn Editor::get_scroller_element(self : Editor) -> @js.Node {
  self.display.scroller
}

///|
pub fn Editor::get_gutter_element(self : Editor) -> @js.Node {
  self.display.gutters
}
