// Linting with markers and tooltips (port of addon/lint/lint.js). The
// configuration and annotations keep the original's JavaScript shapes,
// since linters are (mostly) JavaScript libraries.

///|
using @core {type Editor}

///|
using @model {type TextMarker}

///|
using @selection {type Pos}

///|
using @js {type JsVal, type Node, type Event, type RegExp}

///|
let gutter_id : String = "CodeMirror-lint-markers"

///|
let lint_line_id : String = "CodeMirror-lint-line-"

///|
extern "js" fn page_width(n : Node) -> Double = "(n) => n.ownerDocument.defaultView.innerWidth"

///|
extern "js" fn has_opacity(n : Node) -> Bool = "(n) => n.style.opacity != null"

///|
extern "js" fn num_str(d : Double) -> String = "(d) => String(d)"

///|
fn show_tooltip(cm : Editor, st : LintState, e : Event, content : Node) -> Node {
  let doc = @js.document()
  let tt = @js.create_element(doc, "div")
  let theme = match cm.get_option("theme") {
    String(s) => s
    _ => "default"
  }
  tt.set_class_name("CodeMirror-lint-tooltip cm-s-" + theme)
  ignore(tt.append_child(clone_node(content)))
  if st.options.get("selfContain").truthy() {
    ignore(cm.get_wrapper_element().append_child(tt))
  } else {
    ignore(doc.body().unwrap().append_child(tt))
  }
  let position = Ref::Ref(fn(_e : Event) {  })
  position.val = e => {
    if tt.parent_node() is None {
      return doc.remove_event_listener("mousemove", position.val)
    }
    let top = e.client_y() - tt.offset_height() - 5.0
    let top = if top > 0.0 { top } else { 0.0 }
    let right_limit = page_width(tt) - tt.offset_width()
    let left = e.client_x() + 5.0
    let left = if left < right_limit { left } else { right_limit }
    let left = if left > 0.0 { left } else { 0.0 }
    tt.set_style("top", num_str(top) + "px")
    tt.set_style("left", num_str(left) + "px")
  }
  doc.add_event_listener("mousemove", position.val)
  (position.val)(e)
  if has_opacity(tt) {
    tt.set_style("opacity", "1")
  }
  tt
}

///|
extern "js" fn clone_node(n : Node) -> Node = "(n) => n.cloneNode(true)"

///|
fn rm(elt : Node) -> Unit {
  match elt.parent_node() {
    Some(p) => ignore(p.remove_child(elt))
    None => ()
  }
}

///|
fn hide_tooltip(tt : Node) -> Unit {
  if tt.parent_node() is None {
    return
  }
  if !has_opacity(tt) {
    rm(tt)
  }
  tt.set_style("opacity", "0")
  ignore(@js.set_timeout(() => rm(tt), 600))
}

///|
extern "js" fn detached_from_body(n : Node) -> Bool =
  #|(node) => {
  #|  for (var n = node;; n = n.parentNode) {
  #|    if (n && n.nodeType == 11) n = n.host;
  #|    if (n == document.body) return false;
  #|    if (!n) return true;
  #|  }
  #|}

///|
fn show_tooltip_for(
  cm : Editor,
  st : LintState,
  e : Event,
  content : Node,
  node : Node,
) -> Unit {
  let tooltip : Ref[Node?] = { val: Some(show_tooltip(cm, st, e, content)), }
  let hide = Ref::Ref(fn(_e : Event) {  })
  hide.val = _ => {
    node.remove_event_listener("mouseout", hide.val)
    match tooltip.val {
      Some(t) => {
        hide_tooltip(t)
        tooltip.val = None
      }
      None => ()
    }
  }
  let poll : Ref[Int32] = { val: 0, }
  poll.val = @js.set_interval(
    () => {
      if tooltip.val is Some(_) && detached_from_body(node) {
        (hide.val)(Event::from_jsval(JsVal::undefined()))
      }
      if tooltip.val is None {
        @js.clear_interval(poll.val)
      }
    },
    400,
  )
  node.add_event_listener("mouseout", hide.val)
}

///|
/// The linting state of an editor.
priv struct LintState {
  marked : Array[TextMarker]
  options : JsVal
  linter_options : JsVal
  mut timeout : Int32?
  has_gutter : Bool
  mut on_mouse_over : (Event) -> Unit
  mut waiting_for : Int32
  mut on_change : ((Array[@core.EvArg]) -> Unit)?
}

///|
let lint_key : String = "lint"

///|
fn lint_state(cm : Editor) -> LintState? {
  match cm.state().ext().get(lint_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
extern "js" fn make_options(conf : JsVal) -> JsVal =
  #|(conf) => {
  #|  var defaults = {highlightLines: false, tooltips: true, delay: 500, lintOnChange: true,
  #|    getAnnotations: null, async: false, selfContain: null, formatAnnotation: null, onUpdateLinting: null}
  #|  if (conf instanceof Function) conf = {getAnnotations: conf};
  #|  if (!conf || conf === true) conf = {};
  #|  var options = {}, linterOptions = conf.options || {};
  #|  for (var prop in defaults) options[prop] = defaults[prop];
  #|  for (var prop in conf) {
  #|    if (defaults.hasOwnProperty(prop)) {
  #|      if (conf[prop] != null) options[prop] = conf[prop];
  #|    } else if (!conf.options) {
  #|      linterOptions[prop] = conf[prop];
  #|    }
  #|  }
  #|  return {options: options, linterOptions: linterOptions};
  #|}

///|
fn clear_marks(cm : Editor, st : LintState) -> Unit {
  if st.has_gutter {
    cm.clear_gutter(gutter_id)
  }
  if st.options.get("highlightLines").truthy() {
    clear_error_lines(cm)
  }
  for m in st.marked {
    m.clear()
  }
  st.marked.clear()
}

///|
let lint_line_re : RegExp = RegExp::new("\\bCodeMirror-lint-line-\\w+\\b")

///|
fn clear_error_lines(cm : Editor) -> Unit {
  cm
  .get_doc()
  .each_line(line => {
    match line.wrap_class {
      Some(w) =>
        match lint_line_re.match_str(w) {
          Some(m) =>
            ignore(cm.remove_line_class(Handle(line), "wrap", cls=m.text()))
          None => ()
        }
      None => ()
    }
  })
}

///|
fn make_marker(
  cm : Editor,
  st : LintState,
  labels : Node,
  severity : String,
  multiple : Bool,
  tooltips : JsVal,
) -> Node {
  let doc = @js.document()
  let marker = @js.create_element(doc, "div")
  let mut inner = marker
  marker.set_class_name(
    "CodeMirror-lint-marker CodeMirror-lint-marker-" + severity,
  )
  if multiple {
    inner = marker.append_child(@js.create_element(doc, "div"))
    inner.set_class_name(
      "CodeMirror-lint-marker CodeMirror-lint-marker-multiple",
    )
  }
  if !tooltips.strict_eq(JsVal::from_bool(false)) && !loose_false(tooltips) {
    let inner_ = inner
    inner.add_event_listener("mouseover", e => {
      show_tooltip_for(cm, st, e, labels, inner_)
    })
  }
  marker
}

///|
/// `v == false` in JavaScript.
extern "js" fn loose_false(v : JsVal) -> Bool = "(v) => v == false"

///|
fn severity_of(ann : JsVal) -> String {
  let s = ann.get("severity")
  if s.truthy() {
    s.as_string()
  } else {
    "error"
  }
}

///|
fn annotation_tooltip(ann : JsVal) -> Node {
  let doc = @js.document()
  let tip = @js.create_element(doc, "div")
  tip.set_class_name(
    "CodeMirror-lint-message CodeMirror-lint-message-" + severity_of(ann),
  )
  if !ann.get("messageHTML").is_undefined() {
    tip.set_inner_html(ann.get("messageHTML").as_string())
  } else {
    ignore(
      tip.append_child(
        @js.create_text_node(doc, ann.get("message").as_string()),
      ),
    )
  }
  tip
}

///|
extern "js" fn is_editor_instance(v : JsVal, cm_ctor : JsVal) -> Bool = "(v, C) => v instanceof C"

///|
fn lint_async(cm : Editor, st : LintState, get_annotations : JsVal) -> Unit {
  st.waiting_for += 1
  let id : Ref[Int32] = { val: st.waiting_for, }
  let abort : Ref[(Array[@core.EvArg]) -> Unit] = { val: _ => (), }
  abort.val = cm.on("change", _ => {
    id.val = -1
    cm.off("change", abort.val)
  })
  let callback = @jsapi.js_function(args => {
    cm.off("change", abort.val)
    if st.waiting_for != id.val {
      return JsVal::undefined()
    }
    let mut annotations = args.index(0)
    let arg2 = args.index(1)
    if arg2.truthy() && is_editor_instance(annotations, @jsapi.js_codemirror()) {
      annotations = arg2
    }
    cm.operation(() => update_linting(cm, annotations))
    JsVal::undefined()
  })
  ignore(
    get_annotations.apply(
      @jsapi.js_array_of([
        JsVal::from_string(cm.get_value()),
        callback,
        st.linter_options,
        @jsapi.editor_to_js(cm),
      ]),
    ),
  )
}

///|
extern "js" fn call_then(p : JsVal, f : JsVal) -> Unit = "(p, f) => { p.then(f) }"

///|
/// Run the linter now (`cm.performLint()`).
pub fn start_linting(cm : Editor) -> Unit {
  guard lint_state(cm) is Some(st) else { return }
  let options = st.options
  let mut get_annotations = options.get("getAnnotations")
  if !get_annotations.truthy() {
    get_annotations = match cm.get_helper(Pos::new(0, 0), "lint") {
      Some(h) => h
      None => JsVal::undefined()
    }
  }
  if !get_annotations.truthy() {
    return
  }
  if options.get("async").truthy() || get_annotations.get("async").truthy() {
    lint_async(cm, st, get_annotations)
  } else {
    let annotations = get_annotations.call3(
      JsVal::from_string(cm.get_value()),
      st.linter_options,
      @jsapi.editor_to_js(cm),
    )
    if !annotations.truthy() {
      return
    }
    if annotations.get("then").truthy() {
      call_then(
        annotations,
        @jsapi.js_function(args => {
          cm.operation(() => update_linting(cm, args.index(0)))
          JsVal::undefined()
        }),
      )
    } else {
      cm.operation(() => update_linting(cm, annotations))
    }
  }
}

///|
extern "js" fn group_by_line(annotations : JsVal) -> JsVal =
  #|(annotations) => {
  #|  var lines = [];
  #|  for (var i = 0; i < annotations.length; ++i) {
  #|    var ann = annotations[i], line = ann.from.line;
  #|    (lines[line] || (lines[line] = [])).push(ann);
  #|  }
  #|  return lines;
  #|}

///|
fn update_linting(cm : Editor, annotations_not_sorted : JsVal) -> Unit {
  guard lint_state(cm) is Some(st) else { return }
  let options = st.options
  clear_marks(cm, st)
  let annotations = group_by_line(annotations_not_sorted)
  for line in 0..<annotations.length() {
    let anns = annotations.index(line)
    if !anns.truthy() {
      continue
    }
    let mut max_severity : String? = None
    let tip_label = @js.create_fragment(@js.document())
    for i in 0..<anns.length() {
      let mut ann = anns.index(i)
      let severity = severity_of(ann)
      // getMaxSeverity
      max_severity = if max_severity == Some("error") {
        max_severity
      } else {
        Some(severity)
      }
      if options.get("formatAnnotation").truthy() {
        ann = options.get("formatAnnotation").call1(ann)
      }
      if st.has_gutter {
        ignore(tip_label.append_child(annotation_tooltip(ann)))
      }
      if ann.get("to").truthy() {
        let m = cm.mark_text(
          @jsapi.pos_of_js(ann.get("from")),
          @jsapi.pos_of_js(ann.get("to")),
          options=@model.MarkOptions::new(
            class_name="CodeMirror-lint-mark CodeMirror-lint-mark-" + severity,
          ),
        )
        @jsapi.marker_to_js(m).set("__annotation", ann)
        st.marked.push(m)
      }
    }
    let max = max_severity.unwrap_or("error")
    if st.has_gutter {
      ignore(
        cm.set_gutter_marker(
          Num(line),
          gutter_id,
          Some(
            make_marker(
              cm,
              st,
              tip_label,
              max,
              anns.length() > 1,
              options.get("tooltips"),
            ),
          ),
        ),
      )
    }
    if options.get("highlightLines").truthy() {
      ignore(cm.add_line_class(Num(line), "wrap", lint_line_id + max))
    }
  }
  if options.get("onUpdateLinting").truthy() {
    ignore(
      options
      .get("onUpdateLinting")
      .call3(annotations_not_sorted, annotations, @jsapi.editor_to_js(cm)),
    )
  }
}

///|
let lint_mark_re : RegExp = RegExp::new("\\bCodeMirror-lint-mark-")

///|
extern "js" fn target_class(e : Event) -> String =
  #|(e) => { var t = e.target || e.srcElement; return typeof t.className == "string" ? t.className : String(t.className) }

///|
extern "js" fn target_node(e : Event) -> Node = "(e) => e.target || e.srcElement"

///|
fn on_mouse_over(cm : Editor, st : LintState, e : Event) -> Unit {
  if !lint_mark_re.matches(target_class(e)) {
    return
  }
  let target = target_node(e)
  let box_ = target.get_bounding_client_rect()
  let x = (box_.left() + box_.right()) / 2.0
  let y = (box_.top() + box_.bottom()) / 2.0
  let spans = cm.find_marks_at(cm.coords_char(x, y, mode="client"))
  let tooltip = @js.create_fragment(@js.document())
  let mut any = false
  for span in spans {
    let ann = @jsapi.marker_to_js(span).get("__annotation")
    if ann.truthy() {
      any = true
      ignore(tooltip.append_child(annotation_tooltip(ann)))
    }
  }
  if any {
    show_tooltip_for(cm, st, e, tooltip, target)
  }
}

///|
fn init {
  @core.define_option("lint", Json::boolean(false), handler=(cm, val, old) => {
    let truthy = (j : Json?) => {
      match j {
        None | Some(Null | False) => false
        Some(Number(n, ..)) => n != 0.0
        Some(String(s)) => s != ""
        _ => true
      }
    }
    if truthy(old) {
      match lint_state(cm) {
        Some(st) => {
          clear_marks(cm, st)
          match st.on_change {
            Some(h) => cm.off("change", h)
            None => ()
          }
          cm
          .get_wrapper_element()
          .remove_event_listener("mouseover", st.on_mouse_over)
          match st.timeout {
            Some(t) => @js.clear_timeout(t)
            None => ()
          }
          cm.state().ext().remove(lint_key)
        }
        None => ()
      }
    }
    if truthy(Some(val)) {
      let has_lint_gutter = match cm.get_option("gutters") {
        Array(a) => a.contains(Json::string(gutter_id))
        _ => false
      }
      // The option's JS value (it may be a function or hold functions).
      let conf = {
        let js = @jsapi.js_option(cm, "lint")
        if js.is_undefined() {
          @jsapi.rich_json_to_js(val)
        } else {
          js
        }
      }
      let made = make_options(conf)
      let st : LintState = {
        marked: [],
        options: made.get("options"),
        linter_options: made.get("linterOptions"),
        timeout: None,
        has_gutter: has_lint_gutter,
        on_mouse_over: _ => (),
        waiting_for: 0,
        on_change: None,
      }
      st.on_mouse_over = e => on_mouse_over(cm, st, e)
      cm.state().ext()[lint_key] = JsVal::wrap(st)
      if st.options.get("lintOnChange").truthy() {
        st.on_change = Some(
          cm.on("change", _ => {
            match st.timeout {
              Some(t) => @js.clear_timeout(t)
              None => ()
            }
            st.timeout = Some(
              @js.set_timeout(
                () => start_linting(cm),
                st.options.get("delay").as_int(),
              ),
            )
          }),
        )
      }
      let tooltips = st.options.get("tooltips")
      if !loose_false(tooltips) &&
        !(tooltips.is_string() && tooltips.as_string() == "gutter") {
        cm
        .get_wrapper_element()
        .add_event_listener("mouseover", st.on_mouse_over)
      }
      start_linting(cm)
    }
  })
  @jsapi.define_extension("performLint", (cm, _) => {
    start_linting(@jsapi.editor_of_js(cm))
    JsVal::undefined()
  })
}
