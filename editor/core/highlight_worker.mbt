// HIGHLIGHT WORKER

///|
fn start_worker(cm : Editor, time : Int32) -> Unit {
  if cm.doc.highlight_frontier < cm.display.view_to {
    cm.state.highlight.set(time, () => highlight_worker(cm))
  }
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
  let changed_lines = highlight_slice(
    doc,
    highlight_config(cm),
    imin(doc.first + doc.size(), cm.display.view_to + 500),
    () => {
      if @js.now() > end {
        start_worker(cm, cm.options.work_delay)
        true
      } else {
        false
      }
    },
  )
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
