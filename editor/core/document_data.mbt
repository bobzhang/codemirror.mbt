// DOCUMENT DATA STRUCTURE

///|
/// Updates that start and end at the beginning of a line are treated
/// specially, to make the association of line widgets and marker elements
/// with the text behave more intuitively.
fn is_whole_line_update(doc : Doc, change : ChangeObj) -> Bool {
  change.from.ch == 0 &&
  change.to.ch == 0 &&
  lst(change.text) == "" &&
  (match doc.cm {
    None => true
    Some(cm) => cm.options.whole_line_update_before
  })
}

///|
/// Perform a change on the document data structure.
fn update_doc(
  doc : Doc,
  change : ChangeObj,
  marked_spans : Array[Array[MarkedSpan]?]?,
  estimate_height : ((Line) -> Double)?,
) -> Unit {
  // Measuring a folded line follows its marker to the other endpoint.
  // During a replacement that endpoint may still belong to the old tree.
  let inline_height = if saw_collapsed_spans.val && marked_spans is Some(_) {
    None
  } else {
    estimate_height
  }
  let spans_for = (n : Int32) => {
    match marked_spans {
      Some(ms) => if n < ms.length() { ms[n] } else { None }
      None => None
    }
  }
  let update = (line : Line, text : String, spans : Array[MarkedSpan]?) => {
    update_line(line, text, spans, inline_height)
    signal_later_line(line, "change", [LineArg(line), Change(change)])
  }
  let text = change.text
  let lines_for = (start : Int32, end : Int32) => {
    let result = []
    for i in start..<end {
      result.push(Line::new(text[i], spans_for(i), inline_height))
    }
    result
  }
  let from = change.from
  let to = change.to
  let first_line = get_line(doc, from.line)
  let last_line = get_line(doc, to.line)
  let last_spans = spans_for(text.length() - 1)
  let nlines = to.line - from.line

  // Adjust the line structure
  if change.full {
    // A full change in a linked slice can cover only part of this document.
    doc.insert(from.line, lines_for(0, text.length()))
    doc.remove(from.line + text.length(), nlines + 1)
  } else if is_whole_line_update(doc, change) {
    // This is a whole-line replace. Treated specially to make sure line
    // objects move the way they are supposed to.
    let added = lines_for(0, text.length() - 1)
    update(last_line, last_line.text, last_spans)
    if nlines != 0 {
      doc.remove(from.line, nlines)
    }
    if added.length() > 0 {
      doc.insert(from.line, added)
    }
  } else {
    let (first, last) = @line_text.replacement_edges(
      @js.str_slice(first_line.text, 0, from.ch),
      @js.str_slice(last_line.text, to.ch, last_line.text.length()),
      text,
    )
    if text.length() == 1 {
      update(first_line, first, spans_for(0))
      if nlines > 0 {
        doc.remove(from.line + 1, nlines)
      }
    } else if physical_equal(first_line, last_line) {
      let added = lines_for(1, text.length() - 1)
      added.push(Line::new(last, last_spans, inline_height))
      update(first_line, first, spans_for(0))
      doc.insert(from.line + 1, added)
    } else {
      update(first_line, first, spans_for(0))
      update(last_line, last, last_spans)
      let added = lines_for(1, text.length() - 1)
      if nlines > 1 {
        doc.remove(from.line + 1, nlines - 1)
      }
      doc.insert(from.line + 1, added)
    }
  }
  if inline_height is None && estimate_height is Some(measure) {
    doc.iter_range(from.line, from.line + text.length(), line => {
      let height = measure(line)
      if line.height != height {
        update_line_height(line, height)
      }
      false
    })
  }
  signal_later(doc.emitter, "change", [DocArg(doc), Change(change)])
}

///|
/// The outermost document contains the full extent of a shared marker.
fn Doc::link_root(self : Doc) -> Doc {
  for view = self {
    match view.linked.iter().find_first(link => link.is_parent) {
      Some(parent) => continue parent.doc
      None => break view
    }
  }
}

///|
fn ChangeObj::covers_doc(self : ChangeObj, doc : Doc) -> Bool {
  cmp(self.from, Pos::new(doc.first, 0)) <= 0 &&
  cmp(self.to, line_end_pos(doc, doc.last_line())) >= 0
}

///|
/// Call f for all linked documents.
fn linked_docs(
  doc : Doc,
  f : (Doc, Bool) -> Unit,
  shared_hist_only~ : Bool = false,
) -> Unit {
  fn propagate(doc : Doc, skip : Doc?, shared_hist : Bool) -> Unit {
    for rel in doc.linked {
      if skip is Some(s) && physical_equal(rel.doc, s) {
        continue
      }
      let shared = shared_hist && rel.shared_hist
      if shared_hist_only && !shared {
        continue
      }
      f(rel.doc, shared)
      propagate(rel.doc, Some(doc), shared)
    }
  }

  propagate(doc, None, true)
}

///|
/// Attach a document to an editor.
fn attach_doc(cm : Editor, doc : Doc) -> Unit {
  if doc.cm is Some(_) {
    abort("This document is already in use.")
  }
  cm.doc = doc
  doc.cm = Some(cm)
  estimate_line_heights(cm)
  load_mode(cm)
  set_direction_class(cm)
  cm.options.direction = doc.direction
  if !cm.options.line_wrapping {
    find_max_line(cm)
  }
  cm.options.mode = doc.mode_option
  reg_change(cm)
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
