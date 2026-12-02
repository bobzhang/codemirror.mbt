// Fold markers in the gutter (port of addon/fold/foldgutter.js).

///|
priv struct GutterState {
  options : FoldOptions
  gutter : String
  indicator_open : Indicator
  indicator_folded : Indicator
  mut from : Int32
  mut to : Int32
  mut change_update : Int32?
  handlers : Array[(String, (Array[@core.EvArg]) -> Unit)]
}

///|
let gutter_key : String = "foldGutter"

///|
fn gutter_state(cm : Editor) -> GutterState? {
  match cm.state().ext().get(gutter_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
fn folded_mark(cm : Editor, line : Int32) -> TextMarker? {
  for m in cm.get_doc().find_marks(Pos::new(line, 0), Pos::new(line + 1, 0)) {
    if is_fold_marker(m) {
      match m.find_side(-1) {
        Some(from_pos) if from_pos.line == line => return Some(m)
        _ => ()
      }
    }
  }
  None
}

///|
fn marker_node(spec : Indicator) -> Node {
  match spec {
    IndicatorClass(cls) => {
      let elt = @js.create_element(@js.document(), "div")
      elt.set_class_name(cls + " CodeMirror-guttermarker-subtle")
      elt
    }
    IndicatorNode(n) => clone_node(n)
  }
}

///|
/// The original's `classTest` (from CodeMirror/src/util/dom.js).
fn class_test(cls : String) -> @js.RegExp {
  @js.RegExp::new("(^|\\s)" + cls + "(?:$|\\s)\\s*")
}

///|
fn update_fold_info(cm : Editor, from : Int32, to : Int32) -> Unit {
  guard gutter_state(cm) is Some(st) else { return }
  let opts = Some(st.options)
  let min_size = get_min_fold_size(cm, opts)
  let func = get_range_finder(cm, opts)
  // we can reuse the built-in indicator element if its className matches
  // the new state
  let cls_folded = match st.indicator_folded {
    IndicatorClass(c) => Some(class_test(c))
    _ => None
  }
  let cls_open = match st.indicator_open {
    IndicatorClass(c) => Some(class_test(c))
    _ => None
  }
  let mut cur = from - 1
  cm
  .get_doc()
  .iter_range(from, to, line => {
    cur += 1
    let old = match line.gutter_markers() {
      Some(m) => m.get(st.gutter).map(@model.ViewNode::node)
      None => None
    }
    let mut mark : Node? = None
    if folded_mark(cm, cur) is Some(_) {
      match (cls_folded, old) {
        (Some(re), Some(o)) if re.matches(o.class_name()) => return false
        _ => ()
      }
      mark = Some(marker_node(st.indicator_folded))
    } else {
      let pos = Pos::new(cur, 0)
      match func(cm, pos) {
        Some(range) if range.to.line - range.from.line >= min_size => {
          match (cls_open, old) {
            (Some(re), Some(o)) if re.matches(o.class_name()) => return false
            _ => ()
          }
          mark = Some(marker_node(st.indicator_open))
        }
        _ => ()
      }
    }
    if mark is None && old is None {
      return false
    }
    ignore(cm.set_gutter_marker(Handle(line), st.gutter, mark))
    false
  })
}

///|
fn update_in_viewport(cm : Editor) -> Unit {
  let (vp_from, vp_to) = cm.get_viewport()
  guard gutter_state(cm) is Some(st) else { return }
  cm.operation(() => update_fold_info(cm, vp_from, vp_to))
  st.from = vp_from
  st.to = vp_to
}

///|
fn ev_int(args : Array[@core.EvArg], i : Int32) -> Int32 {
  match args.get(i) {
    Some(IntArg(n)) => n
    _ => -1
  }
}

///|
fn ev_str(args : Array[@core.EvArg], i : Int32) -> String {
  match args.get(i) {
    Some(Str(s)) => s
    _ => ""
  }
}

///|
fn on_gutter_click(cm : Editor, line : Int32, gutter : String) -> Unit {
  guard gutter_state(cm) is Some(st) else { return }
  if gutter != st.gutter {
    return
  }
  match folded_mark(cm, line) {
    Some(m) => m.clear()
    None => fold_code(cm, Pos::new(line, 0), options=st.options)
  }
}

///|
fn on_change(cm : Editor) -> Unit {
  guard gutter_state(cm) is Some(st) else { return }
  st.from = 0
  st.to = 0
  match st.change_update {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  let span = match st.options.fold_on_change_time_span {
    Some(n) if n != 0 => n
    _ => 600
  }
  st.change_update = Some(@js.set_timeout(() => update_in_viewport(cm), span))
}

///|
fn on_viewport_change(cm : Editor) -> Unit {
  guard gutter_state(cm) is Some(st) else { return }
  match st.change_update {
    Some(t) => @js.clear_timeout(t)
    None => ()
  }
  let span = match st.options.update_viewport_time_span {
    Some(n) if n != 0 => n
    _ => 400
  }
  st.change_update = Some(
    @js.set_timeout(
      () => {
        let (vp_from, vp_to) = cm.get_viewport()
        if st.from == st.to || vp_from - st.to > 20 || st.from - vp_to > 20 {
          update_in_viewport(cm)
        } else {
          cm.operation(() => {
            if vp_from < st.from {
              update_fold_info(cm, vp_from, st.from)
              st.from = vp_from
            }
            if vp_to > st.to {
              update_fold_info(cm, st.to, vp_to)
              st.to = vp_to
            }
          })
        }
      },
      span,
    ),
  )
}

///|
fn on_fold(cm : Editor, args : Array[@core.EvArg]) -> Unit {
  guard gutter_state(cm) is Some(st) else { return }
  let line = match args.get(1) {
    Some(PosArg(p)) => p.line
    _ => return
  }
  if line >= st.from && line < st.to {
    update_fold_info(cm, line, line + 1)
  }
}

///|
fn init {
  @core.define_option("foldGutter", Json::boolean(false), handler=(cm, val, old) => {
    if json_truthy(old) {
      match gutter_state(cm) {
        Some(st) => {
          cm.clear_gutter(st.gutter)
          for h in st.handlers {
            cm.off(h.0, h.1)
          }
        }
        None => ()
      }
      cm.state().ext().remove(gutter_key)
    }
    if json_truthy(Some(val)) {
      let options = fold_options_of_json(val)
      let handlers = []
      let st : GutterState = {
        gutter: options.gutter.unwrap_or("CodeMirror-foldgutter"),
        indicator_open: options.indicator_open.unwrap_or(
          IndicatorClass("CodeMirror-foldgutter-open"),
        ),
        indicator_folded: options.indicator_folded.unwrap_or(
          IndicatorClass("CodeMirror-foldgutter-folded"),
        ),
        options,
        from: 0,
        to: 0,
        change_update: None,
        handlers,
      }
      cm.state().ext()[gutter_key] = JsVal::wrap(st)
      update_in_viewport(cm)
      let on = (ty : String, f : (Array[@core.EvArg]) -> Unit) => {
        handlers.push((ty, cm.on(ty, f)))
      }
      on("gutterClick", args => {
        on_gutter_click(cm, ev_int(args, 1), ev_str(args, 2))
      })
      on("changes", _ => on_change(cm))
      on("viewportChange", _ => on_viewport_change(cm))
      on("fold", args => on_fold(cm, args))
      on("unfold", args => on_fold(cm, args))
      on("swapDoc", _ => on_change(cm))
      on("optionChange", args => if ev_str(args, 1) == "mode" { on_change(cm) })
    }
  })
}

///|
fn json_truthy(j : Json?) -> Bool {
  match j {
    None | Some(Null | False) => false
    Some(Number(n, ..)) => n != 0.0
    Some(String(s)) => s != ""
    _ => true
  }
}
