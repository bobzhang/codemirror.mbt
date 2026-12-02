// The editor's handling of the document it displays. These functions take
// or return the editor, so they stay in `core` when the document model moves
// out; document code reaches them only through `DocHost`.

///|
/// Handle the interaction of a change to a document with the editor that
/// this document is part of.
fn make_change_single_doc_in_editor(
  cm : Editor,
  change : ChangeObj,
  spans : Array[Array[MarkedSpan]?]?,
) -> Unit {
  let doc = cm.doc
  let display = cm.display
  let from = change.from
  let to = change.to
  let mut recompute_max_length = false
  let mut check_width_start = from.line
  if !cm.options.line_wrapping {
    check_width_start = line_no_(visual_line(get_line(doc, from.line)))
    doc.iter_range(check_width_start, to.line + 1, line => {
      match display.max_line {
        Some(ml) =>
          if physical_equal(line, ml) {
            recompute_max_length = true
            return true
          }
        None => ()
      }
      false
    })
  }
  if doc.sel.contains(change.from, end=change.to) > -1 {
    signal_cursor_activity(cm)
  }
  update_doc(doc, change, spans, Some(estimate_height(cm)))
  if !cm.options.line_wrapping {
    doc.iter_range(check_width_start, from.line + change.text.length(), line => {
      let len = line_length(line)
      if len > display.max_line_length {
        display.max_line = Some(line)
        display.max_line_length = len
        display.max_line_changed = true
        recompute_max_length = false
      }
      false
    })
    if recompute_max_length {
      cm.cur_op.unwrap().update_max_line = true
    }
  }
  retreat_frontier(doc, from.line)
  start_worker(cm, 400)
  let lendiff = change.text.length() - (to.line - from.line) - 1
  // Remember that these lines changed, for updating the display
  if change.full {
    reg_change(cm)
  } else if from.line == to.line &&
    change.text.length() == 1 &&
    !is_whole_line_update(cm.doc, change) {
    reg_line_change(cm, from.line, "text")
  } else {
    reg_change(cm, from=from.line, to=to.line + 1, lendiff~)
  }
  let changes_handler = cm.emitter.has_handler("changes")
  let change_handler = cm.emitter.has_handler("change")
  if change_handler || changes_handler {
    let obj : ChangeObj = {
      from,
      to,
      text: change.text,
      removed: change.removed,
      origin: change.origin,
      full: false,
    }
    if change_handler {
      signal_later(cm.emitter, "change", [Ed(cm), Change(obj)])
    }
    if changes_handler {
      let op = cm.cur_op.unwrap()
      match op.change_objs {
        Some(arr) => arr.push(obj)
        None => op.change_objs = Some([obj])
      }
    }
  }
  cm.display.sel_for_context_menu = None
}

///|
fn set_direction_class(cm : Editor) -> Unit {
  if cm.doc.direction == "rtl" {
    add_class(cm.display.line_div, "CodeMirror-rtl")
  } else {
    rm_class(cm.display.line_div, "CodeMirror-rtl")
  }
}

///|
fn direction_changed(cm : Editor) -> Unit {
  run_in_op(cm, () => {
    set_direction_class(cm)
    reg_change(cm)
  })
}

///|
fn adjust_scroll_when_above_visible(
  cm : Editor,
  line : Line,
  diff : Double,
) -> Unit {
  let top = match cm.cur_op {
    Some(op) =>
      match op.scroll_top {
        Some(t) => t
        None => cm.doc.scroll_top
      }
    None => cm.doc.scroll_top
  }
  if height_at_line(line) < top {
    add_to_scroll_top(cm, diff)
  }
}

///|
/// Return true when the given mouse event happened in a widget.
fn event_in_widget(display : Display, e : @js.Event) -> Bool {
  if !e.has_target() {
    return true
  }
  let mut n : @js.Node? = Some(e.target())
  while true {
    match n {
      None => return true
      Some(node) => {
        if node == display.wrapper {
          return false
        }
        if (
            node.node_type() == 1 &&
            node.get_attribute("cm-ignore-events") == Some("true")
          ) ||
          (match node.parent_node() {
            Some(p) => p == display.sizer && !(node == display.mover)
            None => false
          }) {
          return true
        }
        n = node.parent_node()
      }
    }
  }
  false
}

///|
/// Find the longest line in the document.
fn find_max_line(cm : Editor) -> Unit {
  let d = cm.display
  let doc = cm.doc
  let first = get_line(doc, doc.first)
  d.max_line = Some(first)
  d.max_line_length = line_length(first)
  d.max_line_changed = true
  doc.iter_all(line => {
    let len = line_length(line)
    if len > d.max_line_length {
      d.max_line_length = len
      d.max_line = Some(line)
    }
    false
  })
}

///|
pub fn select_all(cm : Editor) -> Unit {
  cm.set_selection(
    Pos::new(cm.doc.first_line(), 0),
    head=line_end_pos(cm.doc, cm.doc.last_line()),
    scroll=false,
  )
}

///|
/// Take an unsorted, potentially overlapping set of ranges, and build a
/// selection out of it. Consumes the ranges array.
pub fn normalize_selection(
  cm : Editor?,
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  let may_touch = match cm {
    Some(cm) => cm.options.selections_may_touch
    None => false
  }
  normalize_ranges(ranges, prim_index, may_touch)
}

///|
/// The editor displaying each document. A JavaScript `WeakMap`, so neither
/// keeps the other alive.
let doc_editors : @js.JsVal = new_weak_map()

///|
extern "js" fn new_weak_map() -> @js.JsVal = "() => new WeakMap()"

///|
extern "js" fn weak_map_get(m : @js.JsVal, k : @js.JsVal) -> @js.JsVal = "(m, k) => m.get(k)"

///|
extern "js" fn weak_map_set(
  m : @js.JsVal,
  k : @js.JsVal,
  v : @js.JsVal,
) -> Unit = "(m, k, v) => { m.set(k, v) }"

///|
extern "js" fn weak_map_delete(m : @js.JsVal, k : @js.JsVal) -> Unit = "(m, k) => { m.delete(k) }"

///|
/// The editor displaying `doc`, if any. A function rather than a `Doc`
/// method, since `Doc` moves to the model and the model cannot name `Editor`.
/// The document itself only knows the editor as its `host`.
pub fn doc_editor(doc : Doc) -> Editor? {
  let cm = weak_map_get(doc_editors, @js.JsVal::wrap(doc))
  if cm.is_undefined() {
    None
  } else {
    Some(cm.unsafe_cast())
  }
}

///|
/// Record (or with `None`, forget) the editor displaying `doc`. Called
/// wherever `doc.host` is set.
fn set_doc_editor(doc : Doc, cm : Editor?) -> Unit {
  match cm {
    Some(cm) =>
      weak_map_set(doc_editors, @js.JsVal::wrap(doc), @js.JsVal::wrap(cm))
    None => weak_map_delete(doc_editors, @js.JsVal::wrap(doc))
  }
}

///|
fn line_number_for(options : Options, i : Int32) -> String {
  (options.line_number_formatter)(i + options.first_line_number)
}
