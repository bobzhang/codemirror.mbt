// One slice of the background highlighter: it advances the highlight frontier,
// computing styles for the lines a host shows and parse states for the lines
// before them. The host owns the schedule: the browser editor runs slices from
// a timer with a time budget, a headless host can run them to any line.

///|
fn styles_equal(a : LineStyles, b : LineStyles) -> Bool {
  if a.mode_gen != b.mode_gen || a.ends.length() != b.ends.length() {
    return false
  }
  for i in 0..<a.ends.length() {
    if a.ends[i] != b.ends[i] || a.styles[i] != b.styles[i] {
      return false
    }
  }
  true
}

///|
/// Highlight from the highlight frontier up to line `to` (exclusive): lines
/// from `cfg.view_from` on get styles and saved states, earlier lines only
/// advance the parse state (saving it every fifth line). After each line,
/// `should_yield` decides whether to stop. Moves both frontiers and returns
/// the lines whose styles or classes changed.
pub fn highlight_slice(
  doc : Doc,
  cfg : HighlightConfig,
  to : Int32,
  should_yield : () -> Bool,
) -> Array[Int32] {
  let context = get_context_before(doc, cfg, doc.highlight_frontier)
  let changed_lines = []
  doc.iter_range(context.line, to, line => {
    if context.line >= cfg.view_from {
      // Visible
      let old_styles = line.styles
      let reset_state = if line.text.length() > cfg.max_highlight_length {
        Some(context.state.copy())
      } else {
        None
      }
      let highlighted = highlight_line(
        doc,
        cfg,
        line,
        context,
        force_to_end=true,
      )
      match reset_state {
        Some(r) => context.state = r
        None => ()
      }
      line.set_styles(Some(highlighted.styles))
      let old_cls = line.style_classes
      let new_cls = highlighted.classes
      match new_cls {
        Some(_) => line.set_style_classes(new_cls)
        None => if old_cls is Some(_) { line.set_style_classes(None) }
      }
      let cls_changed = match (old_cls, new_cls) {
        (None, None) => false
        (Some(a), Some(b)) =>
          !physical_equal(a, b) &&
          (a.bg_class != b.bg_class || a.text_class != b.text_class)
        _ => true
      }
      let ischange = match old_styles {
        None => true
        Some(os) => !styles_equal(os, highlighted.styles) || cls_changed
      }
      if ischange {
        changed_lines.push(context.line)
      }
      line.set_state_after(Some(context.save()))
      context.next_line()
    } else {
      if line.text.length() <= cfg.max_highlight_length {
        process_line(doc, cfg, line.text, context)
      }
      line.set_state_after(
        if context.line % 5 == 0 {
          Some(context.save())
        } else {
          None
        },
      )
      context.next_line()
    }
    should_yield()
  })
  doc.set_highlight_frontier(context.line)
  doc.set_mode_frontier(imax(doc.mode_frontier, context.line))
  changed_lines
}
