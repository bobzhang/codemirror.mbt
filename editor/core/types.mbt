// The editor's data types: events, display, measurement, operations, input,
// keymaps, options and the editor itself. Document types are in doc_types.mbt.

///|
/// An argument passed to an event handler.
pub(all) enum EvArg {
  Ed(Editor)
  DocArg(Doc)
  Change(ChangeObj)
  Changes(Array[ChangeObj])
  BeforeChangeArg(BeforeChange)
  BeforeSel(BeforeSelectionChange)
  Ev(@js.Event)
  NodeArg(@js.Node)
  LineArg(Line)
  Marker(TextMarker)
  Widget(LineWidget)
  IntArg(Int32)
  Str(String)
  BoolArg(Bool)
  PosArg(Pos)
  Any(@js.JsVal)
  Null
}

///|
/// A handler for the editor's events.
pub type Handler = (Array[EvArg]) -> Unit

// ---- Display ------------------------------------------------------------------

///|
pub struct LineMapItem {
  start : Int32
  end : Int32
  node : @js.Node
}

///|
pub struct MeasureResult {
  left : Double
  right : Double
  top : Double
  bottom : Double
  rtop : Double
  rbottom : Double
  bogus : Bool
}

///|
pub struct LineMeasure {
  mut map : Array[LineMapItem]
  mut cache : Map[String, MeasureResult]
  mut maps : Array[Array[LineMapItem]]
  mut caches : Array[Map[String, MeasureResult]]
  mut heights : Array[Double]?
  mut width : Double
}

///|
/// The result of rendering a line's content.
pub struct LineBuilder {
  pre : @js.Node
  mut content : @js.Node
  mut col : Int32
  mut pos : Int32
  cm : Editor
  mut trailing_space : Bool
  split_spaces : Bool
  mut map : Array[LineMapItem]
  mut bg_class : String?
  mut text_class : String?
  mut add_token : (
    LineBuilder,
    String,
    String?,
    String?,
    String?,
    String?,
    Map[String, String]?,
  ) -> Unit
}

///|
/// The drawn representation of a visual line.
pub struct LineView {
  line : Line
  rest : Array[Line]?
  size : Int32
  mut node : @js.Node?
  mut text : @js.Node?
  hidden : Bool
  mut measure : LineMeasure?
  mut changes : Array[String]?
  mut line_number : @js.Node?
  mut gutter : @js.Node?
  mut gutter_background : @js.Node?
  mut background : @js.Node?
  mut bg_class : String?
  mut text_class : String?
  mut alignable : Array[@js.Node]?
  mut line_n : Int32
  mut built : LineBuilder?
}

///|
pub struct GutterSpec {
  class_name : String
  style : String?
}

///|
/// A rectangle in some coordinate system.
pub struct Coords {
  mut left : Double
  mut right : Double
  mut top : Double
  mut bottom : Double
  mut other : Coords?
}

///|
pub fn Coords::new(
  left : Double,
  right : Double,
  top : Double,
  bottom : Double,
) -> Coords {
  { left, right, top, bottom, other: None, }
}

///|
pub struct ScrollMeasure {
  client_height : Double
  view_height : Double
  mut scroll_width : Double
  client_width : Double
  view_width : Double
  bar_left : Double
  doc_height : Double
  scroll_height : Double
  native_bar_width : Double
  gutter_width : Double
}

///|
/// A pluggable scrollbar implementation.
pub(open) trait Scrollbars {
  fn update(Self, ScrollMeasure) -> (Double, Double)
  fn set_scroll_left(Self, Double) -> Unit
  fn set_scroll_top(Self, Double) -> Unit
  fn clear(Self) -> Unit
  fn add_class(Self) -> String?
}

///|
pub struct Touch {
  start : Double
  mut moved : Bool
  prev : Touch?
  mut left : Double?
  mut top : Double?
  mut end : Double
}

///|
pub struct DragFunctions {
  enter : (@js.Event) -> Unit
  over : (@js.Event) -> Unit
  start : (@js.Event) -> Unit
  drop : (@js.Event) -> Unit
  leave : (@js.Event) -> Unit
}

///|
pub struct Display {
  mut input : &InputStyle
  scrollbar_filler : @js.Node
  gutter_filler : @js.Node
  line_div : @js.Node
  selection_div : @js.Node
  cursor_div : @js.Node
  measure : @js.Node
  line_measure : @js.Node
  line_space : @js.Node
  mover : @js.Node
  sizer : @js.Node
  mut sizer_width : Double?
  height_forcer : @js.Node
  gutters : @js.Node
  mut line_gutter : @js.Node?
  scroller : @js.Node
  wrapper : @js.Node
  mut view_from : Int32
  mut view_to : Int32
  mut reported_view_from : Int32
  mut reported_view_to : Int32
  mut view : Array[LineView]
  mut rendered_view : Array[LineView]?
  mut external_measured : LineView?
  mut view_offset : Double
  mut last_wrap_height : Double
  mut last_wrap_width : Double
  mut update_line_numbers : Int32?
  mut native_bar_width : Double
  mut bar_height : Double
  mut bar_width : Double
  mut scrollbars_clipped : Bool
  mut line_num_width : Double
  mut line_num_inner_width : Double
  mut line_num_chars : Int32?
  mut align_widgets : Bool
  mut cached_char_width : Double?
  mut cached_text_height : Double?
  mut cached_padding_h : (Double, Double)?
  mut max_line : Line?
  mut max_line_length : Int32
  mut max_line_changed : Bool
  mut wheel_dx : Double
  mut wheel_dy : Double
  mut wheel_start_x : Double?
  mut wheel_start_y : Double
  mut shift : Bool
  mut sel_for_context_menu : Selection?
  mut active_touch : Touch?
  mut gutter_specs : Array[GutterSpec]
  mut scrollbars : &Scrollbars?
  mut blinker : Int32
  mut drag_functions : DragFunctions?
  mut current_wheel_target : @js.Node?
  mut detecting_select_all : Int32
  mut drag_cursor : @js.Node?
  emitter : Emitter[EvArg]
}

///|
pub struct ScrollToPos {
  from : Pos
  to : Pos
  margin : Double
}

///|
pub struct VisibleLines {
  from : Int32
  to : Int32
}

///|
pub struct Viewport {
  top : Double?
  bottom : Double?
  ensure : ScrollToPos?
}

///|
pub struct Dimensions {
  fixed_pos : Double
  gutter_total_width : Double
  gutter_left : Map[String, Double]
  gutter_width : Map[String, Double]
  wrapper_width : Double
}

///|
pub struct DisplayUpdate {
  mut viewport : Viewport?
  mut visible : VisibleLines
  editor_is_hidden : Bool
  wrapper_height : Double
  wrapper_width : Double
  old_display_width : Double
  mut force : Bool
  mut dims : Dimensions
  events : Array[(Emitter[EvArg], String, Array[EvArg])]
}

///|
pub struct PreparedSelection {
  cursors : @js.Node
  selection : @js.Node
  mut te_top : Double?
  mut te_left : Double?
  mut focus : Bool
}

///|
pub struct OpGroup {
  ops : Array[Operation]
  delayed_callbacks : Array[() -> Unit]
}

///|
pub struct Operation {
  cm : Editor
  mut view_changed : Bool
  start_height : Double
  mut force_update : Bool
  mut update_input : Int32
  mut typing : Bool
  mut change_objs : Array[ChangeObj]?
  mut cursor_activity_handlers : Array[Handler]?
  mut cursor_activity_called : Int32
  mut selection_changed : Bool
  mut update_max_line : Bool
  mut scroll_left : Double?
  mut scroll_top : Double?
  mut scroll_to_pos : ScrollToPos?
  mut focus : @js.Node?
  id : Int32
  mut must_update : Bool
  mut update : DisplayUpdate?
  mut updated_display : Bool
  mut bar_measure : ScrollMeasure?
  mut adjust_width_to : Double?
  mut max_scroll_left : Double
  mut prepared_selection : PreparedSelection?
  mut force_scroll : Bool
  mut maybe_hidden_markers : Array[TextMarker]?
  mut maybe_unhidden_markers : Array[TextMarker]?
  mut owns_group : OpGroup?
}

// ---- Input ---------------------------------------------------------------------

///|
/// An input style: the mechanism used to read user input.
pub(open) trait InputStyle {
  fn init(Self, Display) -> Unit
  fn prepare_selection(Self) -> PreparedSelection
  fn show_selection(Self, PreparedSelection, Bool) -> Unit
  fn reset(Self, Bool) -> Unit
  fn get_field(Self) -> @js.Node
  fn supports_touch(Self) -> Bool
  fn focus(Self) -> Unit
  fn blur(Self) -> Unit
  fn reset_position(Self) -> Unit
  fn received_focus(Self) -> Unit
  fn slow_poll(Self) -> Unit
  fn fast_poll(Self) -> Unit
  fn ensure_polled(Self) -> Unit
  fn poll(Self) -> Bool
  fn on_key_press(Self, @js.Event) -> Unit
  fn on_context_menu(Self, @js.Event) -> Unit
  fn read_only_changed(Self, String) -> Unit
  fn screen_reader_label_changed(Self, String?) -> Unit
  fn set_uneditable(Self, @js.Node) -> Unit
  fn needs_content_attribute(Self) -> Bool
  fn show_primary_selection(Self) -> Unit
  /// Read changes made directly to the DOM (contenteditable input only).
  fn update_from_dom(Self) -> Unit = _
}

///|
impl InputStyle with fn update_from_dom(_) {

}

// ---- Keymaps and commands ----------------------------------------------------------

///|
/// Raised (or returned) by commands and handlers to signal that they do not
/// handle a given situation (CodeMirror.Pass).
pub(all) suberror Pass

///|
/// A command run on a host of type `H` (the browser `Editor`, or a native
/// host): an action without parameters, mostly bound to keys.
pub type Command[H] = (H) -> Unit raise

///|
pub(all) enum KeyBinding[H] {
  Cmd(String)
  Fn(Command[H])
  Disabled
  Multi
}

///|
pub(all) enum KeyMapRef[H] {
  Named(String)
  Inline(KeyMap[H])
}

///|
pub struct KeyMap[H] {
  bindings : Map[String, KeyBinding[H]]
  mut fallthrough : Array[KeyMapRef[H]]
  mut dyn_fallthrough : (() -> Array[KeyMapRef[H]])?
  mut attach : ((H, KeyMap[H]?) -> Unit)?
  mut detach : ((H, KeyMap[H]?) -> Unit)?
  mut call : ((String, H) -> KeyBinding[H]?)?
  mut name : String?
}

// ---- Options and editor state ----------------------------------------------------

///|
pub struct Delayed {
  mut id : Int32
  mut f : () -> Unit
  mut time : Double
}

///|
pub struct Composing {
  start : Pos
  mut range : TextMarker
}

///|
pub struct DraggingText {
  f : (@js.Event) -> Unit
  copy : Bool
}

///|
pub struct EditorState {
  key_maps : Array[KeyMap[Editor]]
  overlays : Array[Overlay]
  mut mode_gen : Int32
  mut overwrite : Bool
  mut delaying_blur_event : Bool
  mut focused : Bool
  mut suppress_edits : Bool
  mut paste_incoming : Double
  mut cut_incoming : Double
  mut selecting_text : ((@js.Event?) -> Unit)?
  mut dragging_text : DraggingText?
  highlight : Delayed
  key_seq : Ref[String?]
  mut special_chars : @js.RegExp
  mut last_middle_down : Double
  mut composing : Bool
  /// Per-editor state owned by addons, keyed by addon name.
  ext : Map[String, @js.JsVal]
}

///|
pub(all) struct Options {
  mut value : String
  mut mode : @mode.ModeSpec
  mut indent_unit : Int32
  mut indent_with_tabs : Bool
  mut smart_indent : Bool
  mut tab_size : Int32
  mut line_separator : String?
  mut special_chars : @js.RegExp
  mut special_char_placeholder : (String) -> @js.Node
  mut electric_chars : Bool
  mut input_style : String
  mut spellcheck : Bool
  mut autocorrect : Bool
  mut autocapitalize : Bool
  mut rtl_move_visually : Bool
  mut whole_line_update_before : Bool
  mut theme : String
  mut key_map : String
  mut extra_keys : KeyMap[Editor]?
  mut configure_mouse : ((Editor, String, @js.Event) -> MouseConfig)?
  mut line_wrapping : Bool
  mut gutters : Array[GutterSpec]
  mut fixed_gutter : Bool
  mut cover_gutter_next_to_scrollbar : Bool
  mut scrollbar_style : String
  mut line_numbers : Bool
  mut first_line_number : Int32
  mut line_number_formatter : (Int32) -> String
  mut show_cursor_when_selecting : Bool
  mut reset_selection_on_context_menu : Bool
  mut line_wise_copy_cut : Bool
  mut paste_lines_per_selection : Bool
  mut selections_may_touch : Bool
  /// "false", "true" or "nocursor".
  mut read_only : String
  mut screen_reader_label : String?
  mut disable_input : Bool
  mut drag_drop : Bool
  mut allow_drop_file_types : Array[String]?
  mut cursor_blink_rate : Int32
  mut cursor_scroll_margin : Double
  mut cursor_height : Double
  mut single_cursor_height_per_line : Bool
  mut work_time : Int32
  mut work_delay : Int32
  mut flatten_spans : Bool
  mut add_mode_class : Bool
  mut poll_interval : Int32
  mut undo_depth : Int32
  mut history_event_delay : Int32
  mut viewport_margin : Int32
  mut max_highlight_length : Int32
  mut move_input_with_cursor : Bool
  mut tabindex : Int32?
  mut autofocus : Bool
  mut direction : String
  mut phrases : Map[String, String]?
  mut custom_cursor : ((Editor, Range) -> Pos?)?
  /// Addon-defined options.
  extra : Map[String, Json]
}

///|
pub(all) struct MouseConfig {
  mut unit : String
  mut unit_fn : ((Editor, Pos) -> (Pos, Pos))?
  mut extending : Bool
  mut add_new : Bool
  mut move_on_drag : Bool
}

///|
/// An editor instance.
pub struct Editor {
  id : Int32
  options : Options
  mut doc : Doc
  display : Display
  state : EditorState
  mut cur_op : Operation?
  emitter : Emitter[EvArg]
}
