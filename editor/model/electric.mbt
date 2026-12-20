// Electric characters: typing that re-indents the line.

///|
/// The mode at `pos`: the document's mode, or for a mode that nests others,
/// the innermost one there (CodeMirror's `getModeAt`).
pub fn mode_at(doc : Doc, cfg : HighlightConfig, pos : Pos) -> @mode.Mode {
  let mode = doc.mode
  if !mode.has_inner_mode {
    return mode
  }
  let cfg = cfg.with_tab_fallback()
  @mode.inner_mode(mode, take_token(doc, cfg, pos, false).state).0
}

///|
/// After `inserted` was typed, re-indent (smartly) each line where a cursor
/// now sits after an electric character, or after text the mode's electric
/// input pattern matches (CodeMirror's `triggerElectric`, for a host whose
/// electricChars and smartIndent options are both on). The cursors are
/// visited last to first, skipping one past column 100 and all but the first
/// on a line. `on_indent(line)` is called for each line that changed.
/// `options` is read as `indent_line` reads it, and `highlight` afresh for
/// each lookup (re-indenting a line may change the host's options). Runs in
/// the document host's operation, starting one if needed.
pub fn reindent_electric(
  doc : Doc,
  inserted : String,
  options : () -> IndentOptions,
  highlight : () -> HighlightConfig,
  on_indent : (Int32) -> Unit,
) -> Unit {
  doc.ensure_operation(() => {
    reindent_electric_in_op(doc, inserted, options, highlight, on_indent)
  })
}

///|
fn reindent_electric_in_op(
  doc : Doc,
  inserted : String,
  options : () -> IndentOptions,
  highlight : () -> HighlightConfig,
  on_indent : (Int32) -> Unit,
) -> Unit {
  let sel = doc.sel
  for i = sel.ranges.length() - 1; i >= 0; i = i - 1 {
    let head = sel.ranges[i].head
    if head.ch > 100 || (i != 0 && sel.ranges[i - 1].head.line == head.line) {
      continue
    }
    // Re-indenting a later cursor's line may have run a callback that
    // changed the document: this cursor's line may be gone.
    if !is_line(doc, head.line) {
      continue
    }
    let cfg = highlight()
    // Reading the host's config, or the mode there, may also change it.
    if !is_line(doc, head.line) {
      continue
    }
    let mode = mode_at(doc, cfg, head)
    if !is_line(doc, head.line) {
      continue
    }
    let electric = match mode.electric_chars {
      // Nonempty electric characters decide, even when none was typed.
      Some(chars) if chars != "" => has_code_unit_of(inserted, chars)
      _ =>
        match mode.electric_input {
          Some(input) =>
            input.matches(js_slice(get_line(doc, head.line).text, 0, head.ch))
          None => false
        }
    }
    if electric && indent_line(doc, head.line, Smart, options, highlight()) {
      on_indent(head.line)
    }
  }
}

///|
/// Whether `text` contains any UTF-16 code unit of `units` (as
/// `text.indexOf(units.charAt(j)) > -1` for some `j`).
fn has_code_unit_of(text : String, units : String) -> Bool {
  for j in 0..<units.length() {
    let u = units.code_unit_at(j)
    for k in 0..<text.length() {
      if text.code_unit_at(k) == u {
        return true
      }
    }
  }
  false
}
