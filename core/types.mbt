// Core data types of the editor. Mirrors the object graph of CodeMirror 5.

///|
#derive(Eq, Debug)
pub(all) enum Sticky {
  Before
  After
}

///|
/// A position in the document. `x_rel`, `outside` and `hit_side` are only
/// meaningful for positions returned by coordinate lookups.
pub struct Pos {
  mut line : Int32
  mut ch : Int32
  sticky : Sticky?
  mut x_rel : Double
  mut outside : Int32
  mut hit_side : Bool
}

///|
pub fn Pos::new(line : Int32, ch : Int32, sticky? : Sticky) -> Pos {
  { line, ch, sticky, x_rel: 0.0, outside: 0, hit_side: false, }
}

///|
pub fn Pos::to_string(self : Pos) -> String {
  "Pos(\{self.line}, \{self.ch})"
}

///|
pub impl Show for Pos with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Eq for Pos with fn equal(a, b) {
  a.line == b.line && a.ch == b.ch
}

///|
/// A line of text, plus highlighting/marker state attached to it.
pub struct Line {
  mut text : String
  mut marked_spans : Array[MarkedSpan]?
  mut height : Double
  mut parent : Chunk?
  mut state_after : SavedContext?
  mut styles : LineStyles?
  mut style_classes : StyleClasses?
  mut order : BidiOrder
  mut gutter_markers : Map[String, @js.Node]?
  mut text_class : String?
  mut bg_class : String?
  mut wrap_class : String?
  mut gutter_class : String?
  mut widgets : Array[LineWidget]?
  mut emitter : Emitter?
}

///|
/// Cached bidi ordering of a line.
pub(all) enum BidiOrder {
  NotComputed
  Ltr
  Parts(Array[BidiSpan])
}

///|
#derive(Debug)
pub struct BidiSpan {
  level : Int32
  mut from : Int32
  mut to : Int32
}

///|
/// The highlighting info for a line: a mode generation followed by
/// (end, style) pairs.
pub struct LineStyles {
  mode_gen : Int32
  ends : Array[Int32]
  styles : Array[String?]
}

///|
pub struct StyleClasses {
  mut bg_class : String?
  mut text_class : String?
}

///|
/// A saved highlighting state, with the number of lines the mode looked
/// ahead when producing it.
pub struct SavedContext {
  state : &@mode.ModeState
  look_ahead : Int32
}

///|
/// A node in the document B-tree. Leaves hold lines, branches hold chunks.
pub struct Chunk {
  is_leaf : Bool
  mut lines : Array[Line]
  mut children : Array[Chunk]
  mut size : Int32
  mut height : Double
  mut parent : Chunk?
  mut owner : Doc?
}

///|
pub struct MarkedSpan {
  marker : TextMarker
  mut from : Int32?
  mut to : Int32?
}

///|
/// Options for `mark_text` and `set_bookmark`.
pub struct MarkOptions {
  mut class_name : String?
  mut css : String?
  mut start_style : String?
  mut end_style : String?
  mut title : String?
  mut attributes : Map[String, String]?
  mut inclusive_left : Bool
  mut inclusive_right : Bool
  mut select_left : Bool?
  mut select_right : Bool?
  mut is_atomic : Bool
  mut collapsed : Bool
  mut clear_on_enter : Bool
  mut clear_when_empty : Bool
  mut replaced_with : @js.Node?
  mut widget_node : @js.Node?
  mut handle_mouse_events : Bool
  mut read_only : Bool
  mut add_to_history : Bool
  mut shared : Bool
  mut insert_left : Bool
}

///|
pub fn MarkOptions::new(
  class_name? : String,
  css? : String,
  start_style? : String,
  end_style? : String,
  title? : String,
  attributes? : Map[String, String],
  inclusive_left~ : Bool = false,
  inclusive_right~ : Bool = false,
  select_left? : Bool,
  select_right? : Bool,
  is_atomic~ : Bool = false,
  collapsed~ : Bool = false,
  clear_on_enter~ : Bool = false,
  clear_when_empty~ : Bool = true,
  replaced_with? : @js.Node,
  handle_mouse_events~ : Bool = false,
  read_only~ : Bool = false,
  add_to_history~ : Bool = false,
  shared~ : Bool = false,
  insert_left~ : Bool = false,
) -> MarkOptions {
  {
    class_name,
    css,
    start_style,
    end_style,
    title,
    attributes,
    inclusive_left,
    inclusive_right,
    select_left,
    select_right,
    is_atomic,
    collapsed,
    clear_on_enter,
    clear_when_empty,
    replaced_with,
    widget_node: None,
    handle_mouse_events,
    read_only,
    add_to_history,
    shared,
    insert_left,
  }
}

///|
pub fn MarkOptions::copy(self : MarkOptions) -> MarkOptions {
  { ..self, }
}

///|
/// A handle to a marked range or bookmark.
pub struct TextMarker {
  lines : Array[Line]
  type_ : String
  doc : Doc
  mut id : Int32
  opts : MarkOptions
  mut explicitly_cleared : Bool
  mut widget_height : Double?
  mut parent : TextMarker?
  /// For shared markers spanning linked documents.
  mut shared_markers : Array[TextMarker]?
  mut primary : TextMarker?
  emitter : Emitter
}

///|
/// A block widget displayed above or below a line.
pub struct LineWidget {
  doc : Doc
  node : @js.Node
  mut line : Line?
  mut height : Double?
  cover_gutter : Bool
  no_h_scroll : Bool
  above : Bool
  handle_mouse_events : Bool
  insert_at : Int32?
  class_name : String?
  emitter : Emitter
}

///|
pub struct Range {
  anchor : Pos
  head : Pos
  mut goal_column : Double?
}

///|
pub struct Selection {
  ranges : Array[Range]
  prim_index : Int32
  mut copied : Bool
}

///|
/// A change, as passed to `make_change` and reported in change events.
pub struct ChangeObj {
  mut from : Pos
  mut to : Pos
  mut text : Array[String]
  mut origin : String?
  mut removed : Array[String]?
  full : Bool
}

///|
pub fn ChangeObj::new(
  from : Pos,
  to : Pos,
  text : Array[String],
  origin? : String,
  full~ : Bool = false,
) -> ChangeObj {
  { from, to, text, origin, removed: None, full, }
}

///|
/// The object passed to `beforeChange` handlers.
pub struct BeforeChange {
  mut canceled : Bool
  mut from : Pos
  mut to : Pos
  mut text : Array[String]
  mut origin : String?
  can_update : Bool
  doc : Doc
}

///|
/// The object passed to `beforeSelectionChange` handlers.
pub struct BeforeSelectionChange {
  mut ranges : Array[Range]
  origin : String?
  doc : Doc
}

///|
pub struct HistChange {
  mut from : Pos
  mut to : Pos
  text : Array[String]
  mut origin : String?
  /// Marked spans by document id, then by line offset.
  spans : Map[Int32, Map[Int32, Array[MarkedSpan]]]
}

///|
pub struct ChangeEvent {
  changes : Array[HistChange]
  generation : Int32
}

///|
pub(all) enum HistEvent {
  Sel(Selection)
  Changes(ChangeEvent)
}

///|
pub struct History {
  mut done : Array[HistEvent]
  mut undone : Array[HistEvent]
  mut undo_depth : Int32
  mut last_mod_time : Double
  mut last_sel_time : Double
  mut last_op : Int32
  mut last_sel_op : Int32
  mut last_origin : String?
  mut last_sel_origin : String?
  mut generation : Int32
  mut max_generation : Int32
}

///|
pub struct DocLink {
  doc : Doc
  shared_hist : Bool
  is_parent : Bool
}

///|
/// A document: the text, selection, and history of an editor buffer.
pub struct Doc {
  root : Chunk
  mut first : Int32
  mut scroll_top : Double
  mut scroll_left : Double
  mut cant_edit : Bool
  mut clean_generation : Int32
  mut mode_frontier : Int32
  mut highlight_frontier : Int32
  mut sel : Selection
  mut history : History
  id : Int32
  mut mode_option : @mode.ModeSpec
  mut mode : @mode.Mode
  mut line_sep : String?
  mut direction : String
  mut extending : Bool
  mut cm : Editor?
  mut linked : Array[DocLink]
  emitter : Emitter
}

// ---- Events -----------------------------------------------------------------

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
pub type Handler = (Array[EvArg]) -> Unit

///|
pub struct Emitter {
  handlers : Map[String, Array[Handler]]
}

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
  emitter : Emitter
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
  events : Array[(Emitter, String, Array[EvArg])]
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
pub type Command = (Editor) -> Unit raise

///|
pub(all) enum KeyBinding {
  Cmd(String)
  Fn(Command)
  Disabled
  Multi
}

///|
pub(all) enum KeyMapRef {
  Named(String)
  Inline(KeyMap)
}

///|
pub struct KeyMap {
  bindings : Map[String, KeyBinding]
  mut fallthrough : Array[KeyMapRef]
  mut dyn_fallthrough : (() -> Array[KeyMapRef])?
  mut attach : ((Editor, KeyMap?) -> Unit)?
  mut detach : ((Editor, KeyMap?) -> Unit)?
  mut call : ((String, Editor) -> KeyBinding?)?
  mut name : String?
}

// ---- Options and editor state ----------------------------------------------------

///|
pub struct Overlay {
  mode : @mode.Mode
  spec_name : String?
  is_opaque : Bool
  priority : Int32
}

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
  key_maps : Array[KeyMap]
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
  mut key_seq : String?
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
  mut extra_keys : KeyMap?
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
  /// Look up an embedded mode from the live host options when present.
  mut resolve_mode_option : ((String) -> @mode.Mode?)?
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
  emitter : Emitter
}
