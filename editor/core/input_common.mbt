// Shared input handling.

///|
/// Set when copying, so that, when pasting, we know what kind of
/// selections the copied text was made out of.
let last_copied : Ref[@model.CopiedText?] = { val: None, }

///|
fn set_last_copied(line_wise : Bool, text : Array[String]) -> Unit {
  last_copied.val = Some({ line_wise, text, })
}

///|
/// Apply text the input committed: replace each selection (or the given
/// `sel`), then re-indent for electric characters and keep the cursor in
/// view. Pasting is recognised by the origin or a paste event in the last
/// 200 ms, and cutting likewise.
pub fn apply_text_input(
  cm : Editor,
  inserted : String,
  deleted : Int32,
  sel : Selection?,
  origin : String?,
) -> Unit {
  let doc = cm.doc
  cm.display.shift = false
  let sel = match sel {
    Some(s) => s
    None => doc.sel
  }
  let recent = @js.now() - 200.0
  let paste = origin == Some("paste") || cm.state.paste_incoming > recent
  let origin = match origin {
    Some(o) => o
    None =>
      if paste {
        "paste"
      } else if cm.state.cut_incoming > recent {
        "cut"
      } else {
        "+input"
      }
  }
  let update_input = cm.cur_op.unwrap().update_input
  @model.apply_text_input(
    doc,
    inserted,
    sel,
    origin,
    deleted~,
    paste~,
    overwrite=() => cm.state.overwrite,
    copied=last_copied.val,
    lines_per_selection=cm.options.paste_lines_per_selection,
    on_change=change => {
      signal_later(cm.emitter, "inputRead", [Ed(cm), Change(change)])
    },
  )
  if inserted != "" && !paste {
    trigger_electric(cm, inserted)
  }
  ensure_cursor_visible(cm)
  let op = cm.cur_op.unwrap()
  if op.update_input < 2 {
    op.update_input = update_input
  }
  op.typing = true
  cm.state.paste_incoming = -1.0
  cm.state.cut_incoming = -1.0
}

///|
fn handle_paste(e : @js.Event, cm : Editor) -> Bool {
  let pasted = if e.clipboard_has() { e.clipboard_get("Text") } else { "" }
  if pasted != "" {
    e.prevent_default()
    if !cm.is_read_only() && !cm.options.disable_input && cm.has_focus() {
      run_in_op(cm, () => apply_text_input(cm, pasted, 0, None, Some("paste")))
    }
    return true
  }
  false
}

///|
/// When an electric character is typed, immediately re-indent the line.
fn trigger_electric(cm : Editor, inserted : String) -> Unit {
  if !cm.options.electric_chars || !cm.options.smart_indent {
    return
  }
  @model.reindent_electric(
    cm.doc,
    inserted,
    () => indent_options(cm),
    () => highlight_config(cm),
    line => signal_later(cm.emitter, "electricInput", [Ed(cm), IntArg(line)]),
  )
}

///|
fn disable_browser_magic(
  field : @js.Node,
  spellcheck : Bool,
  autocorrect : Bool,
  autocapitalize : Bool,
) -> Unit {
  field.set_attribute("autocorrect", if autocorrect { "on" } else { "off" })
  field.set_attribute(
    "autocapitalize",
    if autocapitalize {
      "on"
    } else {
      "off"
    },
  )
  field.set_attribute("spellcheck", if spellcheck { "true" } else { "false" })
}

///|
fn hidden_textarea() -> @js.Node {
  let te = elt(
    "textarea",
    style="position: absolute; bottom: -1em; padding: 0; width: 1px; height: 1em; min-height: 1em; outline: none",
  )
  let div = elt(
    "div",
    children=[te],
    style="overflow: hidden; position: relative; width: 3px; height: 0px;",
  )
  // The textarea is kept positioned near the cursor to prevent the fact
  // that it'll be scrolled into view on input from scrolling our fake
  // cursor out of view. On webkit, when wrap=off, paste is very slow. So
  // make the area wide instead.
  if webkit {
    te.set_style("width", "1000px")
  } else {
    te.set_attribute("wrap", "off")
  }
  // If border: 0; -- iOS fails to open keyboard (issue #1287)
  if ios {
    te.set_style("border", "1px solid black")
  }
  div
}
