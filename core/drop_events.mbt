// Drag and drop.

///|
extern "js" fn read_dropped_files(
  e : @js.Event,
  allowed : @js.JsVal,
  done : (FixedArray[String]) -> Unit,
) -> Bool =
  #|(e, allowed, done) => {
  #|  const files = e.dataTransfer && e.dataTransfer.files
  #|  if (!files || !files.length || !window.FileReader || !window.File) return false
  #|  const n = files.length, text = Array(n); let read = 0
  #|  const mark = () => { if (++read == n) done(text.filter(t => t != null)) }
  #|  for (let i = 0; i < n; i++) {
  #|    const file = files[i]
  #|    if (allowed && allowed.indexOf(file.type) == -1) { mark(); continue }
  #|    const reader = new FileReader
  #|    reader.onerror = () => mark()
  #|    reader.onload = () => {
  #|      const content = reader.result
  #|      if (/[\x00-\x08\x0e-\x1f]{2}/.test(content)) { mark(); return }
  #|      text[i] = content
  #|      mark()
  #|    }
  #|    reader.readAsText(file)
  #|  }
  #|  return true
  #|}

///|
extern "js" fn str_array_to_js(a : FixedArray[String]) -> @js.JsVal = "(a) => a"

///|
fn on_drop(cm : Editor, e : @js.Event) -> Unit {
  clear_drag_cursor(cm)
  if signal_dom_event(cm, e) || event_in_widget(cm.display, e) {
    return
  }
  e.prevent_default()
  guard pos_from_mouse(cm, e, liberal=true) is Some(pos) else { return }
  if cm.is_read_only() {
    return
  }
  // Might be a file drop, in which case we simply extract the text and
  // insert it.
  let allowed = match cm.options.allow_drop_file_types {
    Some(a) => str_array_to_js(FixedArray::from_array(a))
    None => @js.JsVal::null()
  }
  if e.data_transfer_file_count() > 0 &&
    read_dropped_files(e, allowed, texts => {
      run_in_op(cm, () => {
        let pos = clip_pos(cm.doc, pos)
        let change = ChangeObj::new(
          pos,
          pos,
          cm.doc.split_lines(
            Array::from_fixed_array(texts).join(cm.doc.line_separator()),
          ),
          origin="paste",
        )
        make_change(cm.doc, change)
        set_selection_replace_history(
          cm.doc,
          simple_selection(
            clip_pos(cm.doc, pos),
            head=clip_pos(cm.doc, change_end(change)),
          ),
        )
      })
    }) {
    return
  }
  // Normal drop
  // Don't do a replace if the drop happened inside of the selected text.
  match cm.state.dragging_text {
    Some(dt) =>
      if cm.doc.sel.contains(pos) > -1 {
        (dt.f)(e)
        // Ensure the editor is re-focused
        ignore(@js.set_timeout(() => cm.display.input.focus(), 20))
        return
      }
    None => ()
  }
  let text = e.data_transfer_get("Text")
  if text != "" {
    let selected = match cm.state.dragging_text {
      Some(dt) if !dt.copy => Some(cm.doc.list_selections())
      _ => None
    }
    set_selection_no_undo(cm.doc, simple_selection(pos, head=pos))
    match selected {
      Some(sel) =>
        for r in sel {
          replace_range_inner(cm.doc, [""], r.anchor, r.head, Some("drag"))
        }
      None => ()
    }
    cm.doc.replace_selection(text, collapse="around", origin="paste")
    cm.display.input.focus()
  }
}

///|
fn on_drag_start(cm : Editor, e : @js.Event) -> Unit {
  if signal_dom_event(cm, e) || event_in_widget(cm.display, e) {
    return
  }
  if !e.has_data_transfer() {
    return
  }
  e.data_transfer_set("Text", cm.doc.get_selection())
  e.data_transfer_set_effect("copyMove")
  // Use dummy image instead of default browsers image.
  if !safari {
    let img = elt("img", style="position: fixed; left: 0; top: 0;")
    img.set_attribute(
      "src", "data:image/gif;base64,R0lGODlhAQABAAAAACH5BAEKAAEALAAAAAABAAEAAAICTAEAOw==",
    )
    e.data_transfer_set_drag_image(img)
  }
}

///|
fn on_drag_over(cm : Editor, e : @js.Event) -> Unit {
  guard pos_from_mouse(cm, e) is Some(pos) else { return }
  let frag = @js.create_fragment(@js.document())
  draw_selection_cursor(cm, pos, frag)
  let dc = match cm.display.drag_cursor {
    Some(dc) => dc
    None => {
      let dc = elt(
        "div",
        class_name="CodeMirror-cursors CodeMirror-dragcursors",
      )
      cm.display.drag_cursor = Some(dc)
      ignore(cm.display.line_space.insert_before(dc, cm.display.cursor_div))
      dc
    }
  }
  ignore(remove_children_and_add(dc, frag))
}

///|
fn clear_drag_cursor(cm : Editor) -> Unit {
  match cm.display.drag_cursor {
    Some(dc) => {
      ignore(cm.display.line_space.remove_child(dc))
      cm.display.drag_cursor = None
    }
    None => ()
  }
}

// ---- Global events ---------------------------------------------------------

///|
let live_editors : Array[Editor] = []

///|
fn for_each_code_mirror(f : (Editor) -> Unit) -> Unit {
  let editors = live_editors.filter(cm => cm.display.wrapper.is_connected())
  if editors.length() > 0 {
    editors[0].operation(() => {
      for cm in editors {
        f(cm)
      }
    })
  }
}

///|
let globals_registered : Ref[Bool] = { val: false, }

///|
fn ensure_global_handlers() -> Unit {
  if globals_registered.val {
    return
  }
  globals_registered.val = true
  // When the window resizes, we need to refresh active editors.
  let mut resize_timer = -1
  let w = @js.window()
  w.add_event_listener("resize", _ => {
    if resize_timer == -1 {
      resize_timer = @js.set_timeout(
        () => {
          resize_timer = -1
          for_each_code_mirror(on_resize)
        },
        100,
      )
    }
  })
  // When the window loses focus, we want to show the editor as blurred
  w.add_event_listener("blur", _ => {
    for_each_code_mirror(cm => on_blur(cm, None))
  })
}

///|
/// Called when the window resizes.
fn on_resize(cm : Editor) -> Unit {
  let d = cm.display
  // Might be a text scaling operation, clear size caches.
  d.cached_char_width = None
  d.cached_text_height = None
  d.cached_padding_h = None
  d.scrollbars_clipped = false
  cm.set_size()
}
