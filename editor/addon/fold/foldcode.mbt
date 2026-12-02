// Code folding (port of addon/fold/foldcode.js).

///|
using @core {type Editor}

///|
using @model {type TextMarker}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node}

///|
/// A foldable range.
pub(all) struct FoldRange {
  from : Pos
  to : Pos
}

///|
/// Finds the foldable range starting at a position.
pub type RangeFinder = (Editor, Pos) -> FoldRange?

///|
/// What replaces folded code.
pub(all) enum FoldWidget {
  WidgetText(String)
  WidgetNode(Node)
  WidgetFn((Pos, Pos) -> FoldWidget)
  /// An explicitly empty widget (the text is just marked).
  NoWidget
}

///|
/// A gutter indicator: a class name or an element (cloned for each line).
pub(all) enum Indicator {
  IndicatorClass(String)
  IndicatorNode(Node)
}

///|
/// Folding options. Unset fields fall back to the editor's `foldOptions`
/// and then to the defaults.
pub struct FoldOptions {
  range_finder : RangeFinder?
  widget : FoldWidget?
  min_fold_size : Int32?
  scan_up : Bool?
  clear_on_enter : Bool?
  // Used by the fold gutter:
  gutter : String?
  indicator_open : Indicator?
  indicator_folded : Indicator?
  fold_on_change_time_span : Int32?
  update_viewport_time_span : Int32?
}

///|
pub fn FoldOptions::new(
  range_finder? : RangeFinder,
  widget? : FoldWidget,
  min_fold_size? : Int32,
  scan_up? : Bool,
  clear_on_enter? : Bool,
  gutter? : String,
  indicator_open? : Indicator,
  indicator_folded? : Indicator,
  fold_on_change_time_span? : Int32,
  update_viewport_time_span? : Int32,
) -> FoldOptions {
  {
    range_finder,
    widget,
    min_fold_size,
    scan_up,
    clear_on_enter,
    gutter,
    indicator_open,
    indicator_folded,
    fold_on_change_time_span,
    update_viewport_time_span,
  }
}

///|
let empty_options : FoldOptions = FoldOptions::new()

///|
let editor_options_key : String = "foldOptions"

///|
/// The editor's `foldOptions`.
fn editor_fold_options(cm : Editor) -> FoldOptions {
  match cm.state().ext().get(editor_options_key) {
    Some(v) => v.unsafe_cast()
    None => empty_options
  }
}

///|
/// Look up an option: in `options`, then the editor's `foldOptions`.
fn[T] opt(
  cm : Editor,
  options : FoldOptions?,
  get : (FoldOptions) -> T?,
  default : T,
) -> T {
  match options {
    Some(o) =>
      match get(o) {
        Some(v) => return v
        None => ()
      }
    None => ()
  }
  match get(editor_fold_options(cm)) {
    Some(v) => v
    None => default
  }
}

///|
pub fn get_range_finder(cm : Editor, options : FoldOptions?) -> RangeFinder {
  opt(cm, options, o => o.range_finder, auto_finder)
}

///|
pub fn get_min_fold_size(cm : Editor, options : FoldOptions?) -> Int32 {
  opt(cm, options, o => o.min_fold_size, 0)
}

///|
fn get_widget(cm : Editor, options : FoldOptions?) -> FoldWidget {
  opt(cm, options, o => o.widget, WidgetText("\u{2194}"))
}

///|
/// Whether a marker is a fold (made by `fold_code`).
pub fn is_fold_marker(m : TextMarker) -> Bool {
  @jsapi.marker_to_js(m).get("__isFold").truthy()
}

///|
fn mark_as_fold(m : TextMarker) -> Unit {
  @jsapi.marker_to_js(m).set("__isFold", JsVal::from_bool(true))
}

///|
fn make_widget(widget : FoldWidget, range : FoldRange) -> Node? {
  match widget {
    WidgetFn(f) => make_widget(f(range.from, range.to), range)
    WidgetText(s) => {
      let text = @js.create_text_node(@js.document(), s)
      let w = @js.create_element(@js.document(), "span")
      ignore(w.append_child(text))
      w.set_class_name("CodeMirror-foldmarker")
      Some(w)
    }
    WidgetNode(n) => Some(clone_node(n))
    NoWidget => None
  }
}

///|
extern "js" fn clone_node(n : Node) -> Node = "(n) => n.cloneNode(true)"

///|
/// How `fold_code` treats an existing fold.
pub(all) enum FoldForce {
  /// Fold if unfolded, unfold if folded.
  Toggle
  /// Only fold.
  Fold
  /// Only unfold.
  Unfold
}

///|
/// Fold (or unfold) the code at `pos`.
pub fn fold_code(
  cm : Editor,
  pos : Pos,
  options? : FoldOptions,
  force~ : FoldForce = Toggle,
) -> Unit {
  let finder = get_range_finder(cm, options)
  let min_size = get_min_fold_size(cm, options)
  let get_range = (pos : Pos, allow_folded : Bool) => {
    let range = match finder(cm, pos) {
      Some(r) if r.to.line - r.from.line >= min_size => r
      _ => return (None, false)
    }
    if force is Fold {
      return (Some(range), false)
    }
    let mut cleared = false
    for m in cm.find_marks_at(range.from) {
      if is_fold_marker(m) {
        if !allow_folded {
          return (None, false)
        }
        cleared = true
        m.clear()
      }
    }
    (Some(range), cleared)
  }
  let mut pos = pos
  let mut found = get_range(pos, true)
  if opt(cm, options, o => o.scan_up, false) {
    while found.0 is None && pos.line > cm.first_line() {
      pos = Pos::new(pos.line - 1, 0)
      found = get_range(pos, false)
    }
  }
  guard found is (Some(range), false) else { return }
  if force is Unfold {
    return
  }
  let widget = make_widget(get_widget(cm, options), range)
  let my_range = cm.mark_text(
    range.from,
    range.to,
    options=@model.MarkOptions::new(
      replaced_with?=widget.map(@model.ViewNode::of_node),
      clear_on_enter=opt(cm, options, o => o.clear_on_enter, true),
    ),
  )
  mark_as_fold(my_range)
  match widget {
    Some(w) =>
      w.add_event_listener("mousedown", e => {
        my_range.clear()
        e.prevent_default()
      })
    None => ()
  }
  ignore(
    my_range.on("clear", args => {
      let all = [@core.EvArg::Ed(cm)]
      all.append(args.map(@core.ev_arg_of_doc))
      cm.signal("unfold", all)
    }),
  )
  cm.signal("fold", [Ed(cm), PosArg(range.from), PosArg(range.to)])
}

///|
/// Whether there is a fold at `pos`.
pub fn is_folded(cm : Editor, pos : Pos) -> Bool {
  cm.find_marks_at(pos).iter().any(is_fold_marker)
}

///|
/// A finder trying each of `finders` in turn.
pub fn combine(finders : Array[RangeFinder]) -> RangeFinder {
  (cm, start) => {
    for f in finders {
      match f(cm, start) {
        Some(r) => return Some(r)
        None => ()
      }
    }
    None
  }
}

///|
/// The default finder: the fold helpers registered for the mode at the
/// position.
pub fn auto_finder(cm : Editor, start : Pos) -> FoldRange? {
  for h in cm.get_helpers(start, "fold") {
    match finder_of_js(h)(cm, start) {
      Some(r) => return Some(r)
      None => ()
    }
  }
  None
}

///|
fn each_line_fold(cm : Editor, force : FoldForce) -> Unit {
  cm.operation(() => {
    for i = cm.first_line(); i <= cm.last_line(); i = i + 1 {
      fold_code(
        cm,
        Pos::new(i, 0),
        options=FoldOptions::new(scan_up=false),
        force~,
      )
    }
  })
}

///|
fn init {
  @core.define_option("foldOptions", Json::null(), handler=(cm, val, _) => {
    cm.state().ext()[editor_options_key] = JsVal::wrap(
      fold_options_of_json(val),
    )
  })
  @core.define_command("toggleFold", cm => fold_code(cm, cm.get_cursor()))
  @core.define_command("fold", cm => fold_code(cm, cm.get_cursor(), force=Fold))
  @core.define_command("unfold", cm => {
    fold_code(
      cm,
      cm.get_cursor(),
      options=FoldOptions::new(scan_up=false),
      force=Unfold,
    )
  })
  @core.define_command("foldAll", cm => each_line_fold(cm, Fold))
  @core.define_command("unfoldAll", cm => each_line_fold(cm, Unfold))
}
