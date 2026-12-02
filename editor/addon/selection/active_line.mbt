// Styling the lines with a cursor (port of addon/selection/active-line.js).

///|
using @core {type Editor}

///|
using @model {type Line, type TextMarker}

///|
using @position {type Pos}

///|
using @js {type JsVal, type Node, type Event}

///|
let wrap_class : String = "CodeMirror-activeline"

///|
let back_class : String = "CodeMirror-activeline-background"

///|
let gutt_class : String = "CodeMirror-activeline-gutter"

///|
fn json_truthy(j : Json?) -> Bool {
  match j {
    None | Some(Null | False) => false
    Some(Number(n, ..)) => n != 0.0
    Some(String(s)) => s != ""
    _ => true
  }
}

///|
priv struct ActiveLines {
  mut lines : Array[Line]
  handler : (Array[@core.EvArg]) -> Unit
}

///|
let active_key : String = "activeLines"

///|
fn active_state(cm : Editor) -> ActiveLines? {
  match cm.state().ext().get(active_key) {
    Some(v) => Some(v.unsafe_cast())
    None => None
  }
}

///|
fn clear_active_lines(cm : Editor, st : ActiveLines) -> Unit {
  for line in st.lines {
    ignore(cm.remove_line_class(Handle(line), "wrap", cls=wrap_class))
    ignore(cm.remove_line_class(Handle(line), "background", cls=back_class))
    ignore(cm.remove_line_class(Handle(line), "gutter", cls=gutt_class))
  }
}

///|
fn update_active_lines(
  cm : Editor,
  st : ActiveLines,
  ranges : Array[@position.Range],
) -> Unit {
  let active : Array[Line] = []
  let non_empty = match cm.get_option("styleActiveLine") {
    Object(o) => json_truthy(o.get("nonEmpty"))
    _ => false
  }
  for range in ranges {
    let skip = if non_empty {
      range.anchor().line != range.head().line
    } else {
      !range.empty()
    }
    if skip {
      continue
    }
    let line = cm.get_doc().get_line_handle_visual_start(Num(range.head().line))
    match active.last() {
      Some(l) if physical_equal(l, line) => ()
      _ => active.push(line)
    }
  }
  if active.length() == st.lines.length() &&
    active.iter().zip(st.lines.iter()).all(p => physical_equal(p.0, p.1)) {
    return
  }
  cm.operation(() => {
    clear_active_lines(cm, st)
    for line in active {
      ignore(cm.add_line_class(Handle(line), "wrap", wrap_class))
      ignore(cm.add_line_class(Handle(line), "background", back_class))
      ignore(cm.add_line_class(Handle(line), "gutter", gutt_class))
    }
    st.lines = active
  })
}

///|
fn option_equal(a : Json, b : Json) -> Bool {
  match (a, b) {
    (Object(_) | Array(_), _) | (_, Object(_) | Array(_)) => false
    _ => json_truthy(Some(a)) == json_truthy(Some(b)) && a == b
  }
}

///|
fn init {
  @core.define_option("styleActiveLine", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    let prev = old.unwrap_or(Json::boolean(false))
    if option_equal(val, prev) {
      return
    }
    if json_truthy(Some(prev)) {
      match active_state(cm) {
        Some(st) => {
          cm.off("beforeSelectionChange", st.handler)
          clear_active_lines(cm, st)
        }
        None => ()
      }
      cm.state().ext().remove(active_key)
    }
    if json_truthy(Some(val)) {
      let holder : Ref[ActiveLines?] = { val: None, }
      let handler = cm.on("beforeSelectionChange", args => {
        match (holder.val, args.get(1)) {
          (Some(st), Some(BeforeSel(sel))) =>
            update_active_lines(cm, st, sel.ranges())
          _ => ()
        }
      })
      let st : ActiveLines = { lines: [], handler, }
      holder.val = Some(st)
      cm.state().ext()[active_key] = JsVal::wrap(st)
      update_active_lines(cm, st, cm.list_selections())
    }
  })
}
