// Shared input handling.

///|
priv struct LastCopied {
  line_wise : Bool
  text : Array[String]
}

///|
/// Set when copying, so that, when pasting, we know what kind of
/// selections the copied text was made out of.
let last_copied : Ref[LastCopied?] = { val: None, }

///|
fn set_last_copied(line_wise : Bool, text : Array[String]) -> Unit {
  last_copied.val = Some({ line_wise, text, })
}

///|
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
  let text_lines = split_lines_auto(inserted)
  let mut multi_paste : Array[Array[String]]? = None
  // When pasting N lines into N selections, insert one line per selection
  if paste && sel.ranges.length() > 1 {
    match last_copied.val {
      Some(lc) if lc.text.join("\n") == inserted =>
        if sel.ranges.length() % lc.text.length() == 0 {
          multi_paste = Some(lc.text.map(t => doc.split_lines(t)))
        }
      _ =>
        if text_lines.length() == sel.ranges.length() &&
          cm.options.paste_lines_per_selection {
          multi_paste = Some(text_lines.map(l => [l]))
        }
    }
  }
  let update_input = cm.cur_op.unwrap().update_input
  // Normal behavior is to insert the new text into every selection
  for i = sel.ranges.length() - 1; i >= 0; i = i - 1 {
    let range = sel.ranges[i]
    let mut from = range.from()
    let mut to = range.to()
    if range.empty() {
      if deleted > 0 {
        // Handle deletion
        from = Pos::new(from.line, from.ch - deleted)
      } else if cm.state.overwrite && !paste {
        // Handle overwrite
        to = Pos::new(
          to.line,
          imin(
            get_line(doc, to.line).text.length(),
            to.ch + lst(text_lines).length(),
          ),
        )
      } else if paste {
        match last_copied.val {
          Some(lc) if lc.line_wise &&
            lc.text.join("\n") == text_lines.join("\n") => {
            from = Pos::new(from.line, 0)
            to = from
          }
          _ => ()
        }
      }
    }
    let change_event = ChangeObj::new(
      from,
      to,
      match multi_paste {
        Some(mp) => mp[i % mp.length()]
        None => text_lines
      },
      origin=match origin {
        Some(o) => o
        None =>
          if paste {
            "paste"
          } else if cm.state.cut_incoming > recent {
            "cut"
          } else {
            "+input"
          }
      },
    )
    make_change(cm.doc, change_event)
    signal_later(cm.emitter, "inputRead", [Ed(cm), Change(change_event)])
  }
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
fn trigger_electric(cm : Editor, inserted : String) -> Unit {
  // When an 'electric' character is inserted, immediately trigger a
  // reindent
  if !cm.options.electric_chars || !cm.options.smart_indent {
    return
  }
  let sel = cm.doc.sel
  for i = sel.ranges.length() - 1; i >= 0; i = i - 1 {
    let range = sel.ranges[i]
    if range.head.ch > 100 ||
      (i != 0 && sel.ranges[i - 1].head.line == range.head.line) {
      continue
    }
    let mode = cm.get_mode_at(range.head)
    let mut indented = false
    match mode.electric_chars {
      Some(ec) =>
        for j in 0..<ec.length() {
          if index_of(inserted, char_at(ec, j)) > -1 {
            indented = indent_line(cm, range.head.line, "smart")
            break
          }
        }
      None =>
        match mode.electric_input {
          Some(re) =>
            if re
              .to_regexp()
              .matches(
                slice(
                  get_line(cm.doc, range.head.line).text,
                  0,
                  end=range.head.ch,
                ),
              ) {
              indented = indent_line(cm, range.head.line, "smart")
            }
          None => ()
        }
    }
    if indented {
      signal_later(cm.emitter, "electricInput", [
        Ed(cm),
        IntArg(range.head.line),
      ])
    }
  }
}

///|
fn copyable_ranges(cm : Editor) -> (Array[String], Array[Range]) {
  let text = []
  let ranges = []
  for r in cm.doc.sel.ranges {
    let line = r.head.line
    let line_range = Range::new(Pos::new(line, 0), Pos::new(line + 1, 0))
    ranges.push(line_range)
    text.push(cm.doc.get_range(line_range.anchor, line_range.head))
  }
  (text, ranges)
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
