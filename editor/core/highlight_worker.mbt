// HIGHLIGHT WORKER

///|
fn start_worker(cm : Editor, time : Int32) -> Unit {
  if cm.doc.highlight_frontier < cm.display.view_to {
    cm.state.highlight.set(time, () => highlight_worker(cm))
  }
}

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
/// The editor's highlighting inputs, read when highlighting starts.
fn highlight_config(cm : Editor) -> HighlightConfig {
  {
    tab_size: cm.options.tab_size,
    flatten_spans: cm.options.flatten_spans,
    add_mode_class: cm.options.add_mode_class,
    max_highlight_length: cm.options.max_highlight_length,
    mode_gen: cm.state.mode_gen,
    overlays: cm.state.overlays,
    view_from: cm.display.view_from,
    view_to: cm.display.view_to,
  }
}

///|
fn highlight_worker(cm : Editor) -> Unit {
  let doc = cm.doc
  if doc.highlight_frontier >= cm.display.view_to {
    return
  }
  let end = @js.now() + cm.options.work_time.to_double()
  let cfg = highlight_config(cm)
  let context = get_context_before(doc, cfg, doc.highlight_frontier)
  let changed_lines = []
  doc.iter_range(
    context.line,
    imin(doc.first + doc.size(), cm.display.view_to + 500),
    line => {
      if context.line >= cm.display.view_from {
        // Visible
        let old_styles = line.styles
        let reset_state = if line.text.length() >
          cm.options.max_highlight_length {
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
        if line.text.length() <= cm.options.max_highlight_length {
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
      if @js.now() > end {
        start_worker(cm, cm.options.work_delay)
        return true
      }
      false
    },
  )
  doc.set_highlight_frontier(context.line)
  doc.set_mode_frontier(imax(doc.mode_frontier, context.line))
  if changed_lines.length() > 0 {
    run_in_op(cm, () => {
      for l in changed_lines {
        reg_line_change(cm, l, "text")
      }
    })
  }
}

///|
/// Used to get the editor into a consistent state again when options
/// change.
fn load_mode(cm : Editor) -> Unit {
  cm.doc.set_mode(@mode.get_mode(cm.mode_config(), cm.doc.mode_option))
  reset_mode_state(cm)
}

///|
fn reset_mode_state(cm : Editor) -> Unit {
  cm.doc.iter_all(line => {
    line.set_state_after(None)
    line.set_styles(None)
    false
  })
  cm.doc.set_mode_frontier(cm.doc.first)
  cm.doc.set_highlight_frontier(cm.doc.first)
  start_worker(cm, 100)
  cm.state.mode_gen += 1
  if cm.cur_op is Some(_) {
    reg_change(cm)
  }
}
