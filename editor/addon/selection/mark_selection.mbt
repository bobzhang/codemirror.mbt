// Marking the selected text (port of addon/selection/mark-selection.js).

///|
priv struct MarkedSelection {
  marks : Array[TextMarker]
  style : String
  on_cursor : (Array[@core.EvArg]) -> Unit
  on_change : (Array[@core.EvArg]) -> Unit
}

///|
let marked_key : String = "markedSelection"

///|
let chunk_size : Int32 = 8

///|
fn cover_range(
  cm : Editor,
  st : MarkedSelection,
  from : Pos,
  to : Pos,
  add_at? : Int32,
) -> Unit {
  if @selection.cmp(from, to) == 0 {
    return
  }
  let mut add_at = add_at
  let mut line = from.line
  while true {
    let start = if line == from.line { from } else { Pos::new(line, 0) }
    let end_line = line + chunk_size
    let at_end = end_line >= to.line
    let end = if at_end { to } else { Pos::new(end_line, 0) }
    let mark = cm.mark_text(
      start,
      end,
      options=@core.MarkOptions::new(class_name=st.style),
    )
    match add_at {
      None => st.marks.push(mark)
      Some(i) => {
        st.marks.insert(i, mark)
        add_at = Some(i + 1)
      }
    }
    if at_end {
      break
    }
    line = end_line
  }
}

///|
fn clear_marked(st : MarkedSelection) -> Unit {
  for m in st.marks {
    m.clear()
  }
  st.marks.clear()
}

///|
fn reset_marked(cm : Editor, st : MarkedSelection) -> Unit {
  clear_marked(st)
  for r in cm.list_selections() {
    cover_range(cm, st, r.from(), r.to())
  }
}

///|
fn update_marked(cm : Editor, st : MarkedSelection) -> Unit {
  if !cm.something_selected() {
    return clear_marked(st)
  }
  if cm.list_selections().length() > 1 {
    return reset_marked(cm, st)
  }
  let from = cm.get_cursor(which="start")
  let to = cm.get_cursor(which="end")
  if st.marks.length() == 0 {
    return cover_range(cm, st, from, to)
  }
  let mut cover_start = st.marks[0].find()
  let mut cover_end = st.marks[st.marks.length() - 1].find()
  guard (cover_start, cover_end) is (Some(cs), Some(ce)) &&
    to.line - from.line > chunk_size &&
    @selection.cmp(from, ce.1) < 0 &&
    @selection.cmp(to, cs.0) > 0 else {
    return reset_marked(cm, st)
  }
  ignore(ce)
  while cover_start is Some(cs) && @selection.cmp(from, cs.0) > 0 {
    st.marks.remove(0).clear()
    cover_start = match st.marks.get(0) {
      Some(m) => m.find()
      None => None
    }
  }
  match cover_start {
    Some(cs) if @selection.cmp(from, cs.0) < 0 =>
      if cs.1.line - from.line < chunk_size {
        st.marks.remove(0).clear()
        cover_range(cm, st, from, cs.1, add_at=0)
      } else {
        cover_range(cm, st, from, cs.0, add_at=0)
      }
    _ => ()
  }
  while cover_end is Some(ce) && @selection.cmp(to, ce.1) < 0 {
    ignore(st.marks.pop().map(m => m.clear()))
    cover_end = match st.marks.last() {
      Some(m) => m.find()
      None => None
    }
  }
  match cover_end {
    Some(ce) if @selection.cmp(to, ce.1) > 0 =>
      if to.line - ce.0.line < chunk_size {
        ignore(st.marks.pop().map(m => m.clear()))
        cover_range(cm, st, ce.0, to)
      } else {
        cover_range(cm, st, ce.1, to)
      }
    _ => ()
  }
}

///|
fn init {
  @core.define_option("styleSelectedText", Json::boolean(false), handler=(
    cm,
    val,
    old,
  ) => {
    let prev = json_truthy(old)
    let ext = cm.state().ext()
    if json_truthy(Some(val)) && !prev {
      let holder : Ref[MarkedSelection?] = { val: None, }
      let st : MarkedSelection = {
        marks: [],
        style: match val {
          String(s) => s
          _ => "CodeMirror-selectedtext"
        },
        on_cursor: cm.on("cursorActivity", _ => {
          match holder.val {
            Some(st) => cm.operation(() => update_marked(cm, st))
            None => ()
          }
        }),
        on_change: cm.on("change", _ => {
          match holder.val {
            Some(st) if st.marks.length() > 0 =>
              cm.operation(() => clear_marked(st))
            _ => ()
          }
        }),
      }
      holder.val = Some(st)
      ext[marked_key] = JsVal::wrap(st)
      reset_marked(cm, st)
    } else if !json_truthy(Some(val)) && prev {
      match ext.get(marked_key) {
        Some(v) => {
          let st : MarkedSelection = v.unsafe_cast()
          cm.off("cursorActivity", st.on_cursor)
          cm.off("change", st.on_change)
          clear_marked(st)
        }
        None => ()
      }
      ext.remove(marked_key)
    }
  })
}
