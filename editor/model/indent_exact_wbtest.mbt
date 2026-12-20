// Smart indentation from exact states leaves a line alone when a callback
// changed the document under it.

///|
/// Runs once, when an indentation decision is asked for.
let decision_hook : Ref[(() -> Unit)?] = { val: None, }

///|
impl @mode.ModeState for Sum with fn indent_decision(_, _, _, _) {
  if decision_hook.val is Some(hook) {
    decision_hook.val = None
    hook()
  }
  Some(Column(4))
}

///|
fn indenting_sum_mode() -> @mode.Mode {
  @mode.Mode::new(
    "sum",
    _ => { sum: 7, },
    has_indent=true,
    exact_indent=true,
    independent_copies=true,
  )
}

///|
fn indent_options() -> IndentOptions {
  { tab_size: 4, indent_unit: 2, indent_with_tabs: false, }
}

///|
fn smart(
  doc : Doc,
  n : Int32,
  options~ : () -> IndentOptions = indent_options,
) -> Bool {
  indent_line(doc, n, Smart, options, checkpoint_config())
}

///|
test "smart indentation from exact states, undisturbed" {
  let doc = Doc::new(numbered(20))
  doc.set_mode(indenting_sum_mode())
  assert_true(smart(doc, 12))
  assert_eq(doc.get_line(12), Some("    line 12"))
}

///|
test "an edit during the replay leaves the line alone" {
  let doc = Doc::new(
    numbered(20, at=i => if i == 3 { Some("EDIT") } else { None }),
  )
  doc.set_mode(indenting_sum_mode())
  // The target line itself is deleted while its state is computed.
  edit_hook.val = Some(() => {
    doc.replace_range("", Pos::new(5, 0), to=Pos::new(20, 0))
  })
  assert_false(smart(doc, 12))
  assert_true(doc.get_line(12) is None)
  edit_hook.val = None
}

///|
test "an edit while the mode answers leaves the line alone" {
  for
    edit in [
      (doc : Doc) => doc.replace_range("", Pos::new(0, 0), to=Pos::new(15, 0)),
      (doc : Doc) => doc.replace_range("x", Pos::new(1, 0)),
      (doc : Doc) => doc.set_mode(indenting_sum_mode()),
    ] {
    let doc = Doc::new(numbered(20))
    doc.set_mode(indenting_sum_mode())
    decision_hook.val = Some(() => edit(doc))
    assert_false(smart(doc, 12))
    assert_true(decision_hook.val is None)
    assert_true(doc.get_line(doc.first + doc.size() - 1) is Some(_))
  }
  // Nothing was indented: line 12, where it still exists, is untouched.
  let doc = Doc::new(numbered(20))
  doc.set_mode(indenting_sum_mode())
  decision_hook.val = Some(() => doc.replace_range("x", Pos::new(1, 0)))
  assert_false(smart(doc, 12))
  assert_eq(doc.get_line(12), Some("  line 12"))
}

///|
test "an edit while the options are read leaves the line alone" {
  for second in [false, true] {
    let doc = Doc::new(numbered(20))
    doc.set_mode(indenting_sum_mode())
    let reads = Ref::new(0)
    let options = () => {
      reads.val += 1
      if reads.val == (if second { 2 } else { 1 }) {
        doc.replace_range("", Pos::new(0, 0), to=Pos::new(15, 0))
      }
      indent_options()
    }
    assert_false(smart(doc, 12, options~))
    assert_eq(doc.size(), 5)
  }
}

///|
test "a renumbering during the replay leaves the line alone" {
  let parent = Doc::new(
    numbered(40, at=i => if i == 25 { Some("EDIT") } else { None }),
  )
  let child = parent.linked_doc(from=20, to=35)
  child.set_mode(indenting_sum_mode())
  // Reading line 25 inserts two lines above the child: line 30 is then
  // another line.
  edit_hook.val = Some(() => parent.replace_range("p\nq\n", Pos::new(0, 0)))
  assert_false(smart(child, 30))
  assert_eq(child.first, 22)
  assert_eq(child.get_line(30), Some("  line 28"))
  // Undisturbed, it indents.
  assert_true(smart(child, 30))
  assert_eq(child.get_line(30), Some("    line 28"))
}

///|
test "indenting a selection when the mode's answer edits the document" {
  let doc = Doc::new("a\nbc")
  doc.set_mode(indenting_sum_mode())
  doc.set_selection(Pos::new(1, 0), head=Pos::new(1, 2))
  // Joining the lines moves the range; where it started is gone.
  decision_hook.val = Some(() => {
    doc.replace_range("", Pos::new(0, 1), to=Pos::new(1, 0))
  })
  indent_selection(doc, Smart, indent_options, () => checkpoint_config())
  assert_eq(doc.get_value(), "abc")
  // The range moved with the join and keeps its end; its start is clipped.
  assert_true(doc.sel.ranges[0].to() == Pos::new(0, 3))
}

///|
test "electric re-indenting when the mode's answer edits the document" {
  let doc = Doc::new("a\nb}\nc}")
  doc.set_mode(
    @mode.Mode::new(
      "sum",
      _ => { sum: 7, },
      has_indent=true,
      exact_indent=true,
      independent_copies=true,
      // A pattern before the cursor: the line is read.
      electric_input=@mode.ElectricInput::of("\\}$", text => {
        text.has_suffix("}")
      }),
    ),
  )
  doc.set_selections(
    [
      Range::new(Pos::new(1, 2), Pos::new(1, 2)),
      Range::new(Pos::new(2, 2), Pos::new(2, 2)),
    ],
    primary=1,
  )
  // Line 2 is visited first; its answer leaves one line.
  decision_hook.val = Some(() => {
    doc.replace_range("x", Pos::new(0, 0), to=Pos::new(2, 2))
  })
  let changed = []
  reindent_electric(doc, "}", indent_options, () => checkpoint_config(), line => {
    changed.push(line)
  })
  assert_eq(changed, [])
  assert_eq(doc.get_value(), "x")
}

///|
test "a mode without exact states is checked for edits too" {
  for line in ["  ", "  y"] {
    let doc = Doc::new("a\n\{line}")
    doc.set_mode(@mode.Mode::new("sum", _ => { sum: 7, }, has_indent=true))
    decision_hook.val = Some(() => {
      doc.replace_range("abc", Pos::new(0, 0), to=Pos::new(1, line.length()))
    })
    assert_false(smart(doc, 1))
    assert_eq(doc.get_value(), "abc")
  }
}

///|
test "smart indentation asked for during update_doc leaves the line alone" {
  for exact in [true, false] {
    let doc = Doc::new("a\nb\nc\nd")
    doc.set_mode(
      @mode.Mode::new(
        "sum",
        _ => { sum: 7, },
        has_indent=true,
        exact_indent=exact,
        independent_copies=true,
      ),
    )
    let change = ChangeObj::new(Pos::new(0, 0), Pos::new(1, 0), ["", ""])
    let answers = []
    update_doc(
      doc,
      change,
      None,
      Some(_ => {
        answers.push(smart(doc, 2))
        1.0
      }),
    )
    assert_true(answers.length() > 0)
    assert_true(answers.iter().all(changed => !changed))
    // Afterwards it indents.
    assert_true(smart(doc, 2))
  }
}

///|
test "electric re-indenting when reading the host's config edits the document" {
  let doc = Doc::new("a\nb}")
  doc.set_mode(
    @mode.Mode::new(
      "sum",
      _ => { sum: 7, },
      has_indent=true,
      exact_indent=true,
      independent_copies=true,
      electric_input=@mode.ElectricInput::of("\\}$", text => {
        text.has_suffix("}")
      }),
    ),
  )
  doc.set_cursor(Pos::new(1, 2))
  let reads = Ref::new(0)
  let highlight = () => {
    reads.val += 1
    if reads.val == 1 {
      doc.replace_range("", Pos::new(0, 1), to=Pos::new(1, 2))
    }
    checkpoint_config()
  }
  reindent_electric(doc, "}", indent_options, highlight, _ => ())
  assert_eq(doc.get_value(), "a")
}
