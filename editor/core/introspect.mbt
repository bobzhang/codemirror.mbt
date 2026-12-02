// Accessors used by the JavaScript API layer and addons.

///|
pub fn Editor::emitter(self : Editor) -> Emitter[EvArg] {
  self.emitter
}

///|
pub fn Editor::trigger_event(self : Editor, ty : String, e : @js.Event) -> Unit {
  match ty {
    "keydown" => self.trigger_on_key_down(e)
    "keypress" => self.trigger_on_key_press(e)
    "keyup" => self.trigger_on_key_up(e)
    "mousedown" => self.trigger_on_mouse_down(e)
    _ => ()
  }
}

///|
pub fn Coords::left(self : Coords) -> Double {
  self.left
}

///|
pub fn Coords::right(self : Coords) -> Double {
  self.right
}

///|
pub fn Coords::top(self : Coords) -> Double {
  self.top
}

///|
pub fn Coords::bottom(self : Coords) -> Double {
  self.bottom
}

///|
pub fn Coords::other(self : Coords) -> Coords? {
  self.other
}

///|
pub fn Display::view_from(self : Display) -> Int32 {
  self.view_from
}

///|
pub fn Display::view_to(self : Display) -> Int32 {
  self.view_to
}

///|
pub fn Display::view_lines(
  self : Display,
) -> Array[(Line, @js.Node?, Int32, @js.Node?)] {
  self.view.map(v => (v.line, v.node, v.size, v.text))
}

///|
pub fn Display::wrapper(self : Display) -> @js.Node {
  self.wrapper
}

///|
pub fn Display::scroller(self : Display) -> @js.Node {
  self.scroller
}

///|
pub fn Display::line_div(self : Display) -> @js.Node {
  self.line_div
}

///|
pub fn Display::line_space(self : Display) -> @js.Node {
  self.line_space
}

///|
pub fn Display::sizer(self : Display) -> @js.Node {
  self.sizer
}

///|
pub fn Display::mover(self : Display) -> @js.Node {
  self.mover
}

///|
pub fn Display::gutters(self : Display) -> @js.Node {
  self.gutters
}

///|
pub fn Display::cursor_div(self : Display) -> @js.Node {
  self.cursor_div
}

///|
pub fn Display::selection_div(self : Display) -> @js.Node {
  self.selection_div
}

///|
pub fn Display::measure_node(self : Display) -> @js.Node {
  self.measure
}

///|
pub fn Display::line_measure(self : Display) -> @js.Node {
  self.line_measure
}

///|
pub fn Display::input(self : Display) -> &InputStyle {
  self.input
}

///|
pub fn Display::shift(self : Display) -> Bool {
  self.shift
}

///|
pub fn Display::set_shift(self : Display, v : Bool) -> Unit {
  self.shift = v
}

///|
pub fn Display::bar_width(self : Display) -> Double {
  self.bar_width
}

///|
pub fn Display::bar_height(self : Display) -> Double {
  self.bar_height
}

///|
pub fn Display::native_bar_width(self : Display) -> Double {
  self.native_bar_width
}

///|
pub fn Display::view_offset(self : Display) -> Double {
  self.view_offset
}

///|
pub fn Display::max_line(self : Display) -> Line? {
  self.max_line
}

///|
pub fn Display::cached_text_height(self : Display) -> Double? {
  self.cached_text_height
}

///|
pub fn Display::external_measured_line(self : Display) -> Line? {
  self.external_measured.map(v => v.line)
}

///|
pub fn Display::gutter_specs(self : Display) -> Array[GutterSpec] {
  self.gutter_specs
}

///|
pub fn GutterSpec::class_name(self : GutterSpec) -> String {
  self.class_name
}

///|
pub fn Operation::id(self : Operation) -> Int32 {
  self.id
}

///|
pub fn Operation::set_force_update(self : Operation) -> Unit {
  self.force_update = true
}

///|
pub fn Operation::set_selection_changed(self : Operation) -> Unit {
  self.selection_changed = true
}

///|
pub fn Editor::core_option_names() -> Array[String] {
  core_option_names.copy()
}

///|
pub fn EditorState::overlays(self : EditorState) -> Array[Overlay] {
  self.overlays
}

///|
pub fn EditorState::focused(self : EditorState) -> Bool {
  self.focused
}

///|
pub fn EditorState::overwrite(self : EditorState) -> Bool {
  self.overwrite
}

///|
pub fn EditorState::key_seq(self : EditorState) -> String? {
  self.key_seq
}

///|
pub fn EditorState::ext(self : EditorState) -> Map[String, @js.JsVal] {
  self.ext
}

///|
pub fn EditorState::key_maps(self : EditorState) -> Array[KeyMap[Editor]] {
  self.key_maps
}

///|
pub fn KeyMap::bindings(
  self : KeyMap[Editor],
) -> Map[String, KeyBinding[Editor]] {
  self.bindings
}

///|
pub fn KeyMap::fallthrough(self : KeyMap[Editor]) -> Array[KeyMapRef[Editor]] {
  self.fallthrough
}

///|
pub fn KeyMap::set_call(
  self : KeyMap[Editor],
  f : (String, Editor) -> KeyBinding[Editor]?,
) -> Unit {
  self.call = Some(f)
}

///|
pub fn KeyMap::set_dyn_fallthrough(
  self : KeyMap[Editor],
  f : () -> Array[KeyMapRef[Editor]],
) -> Unit {
  self.dyn_fallthrough = Some(f)
}

///|
pub fn KeyMap::set_attach(
  self : KeyMap[Editor],
  f : (Editor, KeyMap[Editor]?) -> Unit,
) -> Unit {
  self.attach = Some(f)
}

///|
pub fn KeyMap::set_detach(
  self : KeyMap[Editor],
  f : (Editor, KeyMap[Editor]?) -> Unit,
) -> Unit {
  self.detach = Some(f)
}

///|
pub fn KeyMap::name(self : KeyMap[Editor]) -> String? {
  self.name
}
