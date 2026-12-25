// Document data types: the object graph of a CodeMirror 5 document (lines, the
// line tree, marks, line widgets, selections, changes and history), and the
// events these objects signal. The editor's own types are in types.mbt.

///|
/// A line of text, plus highlighting/marker state attached to it.
pub struct Line {
  mut text : String
  mut marked_spans : Array[MarkedSpan]?
  mut height : Double
  mut parent : Chunk?
  mut state_after : SavedContext?
  /// The exact query's own checkpoint: see `exact_state_before`.
  mut exact_after : ExactCheckpoint?
  mut styles : LineStyles?
  mut style_classes : StyleClasses?
  mut order : BidiOrder
  mut gutter_markers : Map[String, ViewNode]?
  mut text_class : String?
  mut bg_class : String?
  mut wrap_class : String?
  mut gutter_class : String?
  mut widgets : Array[LineWidget]?
  mut emitter : Emitter[DocEvArg]?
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
  mut replaced_with : ViewNode?
  /// A replacement shown as text for headless/non-DOM hosts (the native
  /// view); like `replaced_with`, it collapses the range. The browser
  /// renderer draws `widget_node` only and ignores `replaced_text`.
  mut replaced_text : String?
  /// Whether the mark is a fold (upstream's `__isFold`, set by the fold
  /// addon).
  mut is_fold : Bool
  mut widget_node : ViewNode?
  mut handle_mouse_events : Bool
  mut read_only : Bool
  mut add_to_history : Bool
  mut shared : Bool
  mut insert_left : Bool
}

///|
#alias(new, pending_deprecated="Use `MarkOptions(...)` instead")
pub fn MarkOptions::MarkOptions(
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
  replaced_with? : ViewNode,
  replaced_text? : String,
  is_fold~ : Bool = false,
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
    replaced_text,
    is_fold,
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
  emitter : Emitter[DocEvArg]
}

///|
/// A block widget displayed above or below a line.
pub struct LineWidget {
  doc : Doc
  node : ViewNode
  mut line : Line?
  mut height : Double?
  cover_gutter : Bool
  no_h_scroll : Bool
  above : Bool
  handle_mouse_events : Bool
  insert_at : Int32?
  class_name : String?
  emitter : Emitter[DocEvArg]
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
#alias(new, pending_deprecated="Use `ChangeObj(...)` instead")
pub fn ChangeObj::ChangeObj(
  from : Pos,
  to : Pos,
  text : Array[String],
  origin? : String,
  removed? : Array[String],
  full~ : Bool = false,
) -> ChangeObj {
  { from, to, text, origin, removed, full, }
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
  /// What the exact query trusts: see `exact_state_before`.
  exact : ExactCache
  mut sel : Selection
  mut history : History
  id : Int32
  mut mode_option : @mode.ModeSpec
  mut mode : @mode.Mode
  mut line_sep : String?
  mut direction : String
  mut extending : Bool
  /// The editor displaying this document, as document-side code sees it.
  mut host : &DocHost?
  mut linked : Array[DocLink]
  emitter : Emitter[DocEvArg]
}

// ---- Events -----------------------------------------------------------------

///|
/// Arguments of events signalled by documents, lines, markers and line
/// widgets. These carry only model values; the editor's own events use
/// `EvArg`, which can also carry the editor, DOM events and nodes.
pub(all) enum DocEvArg {
  DocArg(Doc)
  Change(ChangeObj)
  BeforeChangeArg(BeforeChange)
  BeforeSel(BeforeSelectionChange)
  LineArg(Line)
  PosArg(Pos)
}

///|
/// A handler for the events of documents, lines, markers and line widgets.
pub type DocHandler = (Array[DocEvArg]) -> Unit
