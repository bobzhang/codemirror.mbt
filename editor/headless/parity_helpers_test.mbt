// Replays parity_test.mbt's fixtures through `Session`, and compares every
// line's spans with upstream CodeMirror 5's after each step.

///|
priv enum Step {
  Edit(String, (Int32, Int32), (Int32, Int32)?)
  Undo
  Redo
}

///|
fn apply_step(doc : @model.Doc, step : Step) -> Unit {
  match step {
    Edit(text, (line, ch), to) =>
      doc.replace_range(
        text,
        @selection.Pos::new(line, ch),
        to?=to.map(p => @selection.Pos::new(p.0, p.1)),
      )
    Undo => doc.undo()
    Redo => doc.redo()
  }
}

///|
/// Highlight everything, either in one call or one line per call.
fn highlight_all(session : @headless.Session, one_line_slices : Bool) -> Unit {
  let doc = session.doc()
  let end = doc.first + doc.size()
  if one_line_slices {
    while session.highlighted_to() < end {
      ignore(session.highlight_to(end, max_lines=1))
    }
  } else {
    ignore(session.highlight_to(end))
  }
}

///|
fn check_step(
  session : @headless.Session,
  expected : Array[Array[@tokenizer.Span]],
  label : String,
) -> Unit raise {
  let doc = session.doc()
  assert_eq(doc.size(), expected.length(), msg=label)
  for i, spans in expected {
    let line = doc.first + i
    assert_eq(
      session.line_spans(line),
      Some(spans),
      msg="\{label} line \{line}",
    )
  }
}

///|
fn check_parity(
  mime : String,
  tab_size : Int32,
  text : String,
  steps : Array[Step],
  expected : Array[Array[Array[@tokenizer.Span]]],
) -> Unit raise {
  assert_eq(expected.length(), steps.length() + 1)
  for one_line_slices in [false, true] {
    let session = @headless.Session::new(
      text,
      mode=@mode.ModeSpec::new(mime),
      config=@mode.ModeConfig::new(indent_unit=2, tab_size~),
    )
    let label = if one_line_slices { "sliced" } else { "whole" }
    highlight_all(session, one_line_slices)
    check_step(session, expected[0], "\{mime} \{label} load")
    for i, step in steps {
      apply_step(session.doc(), step)
      highlight_all(session, one_line_slices)
      check_step(session, expected[i + 1], "\{mime} \{label} step \{i + 1}")
    }
    session.dispose()
  }
}
