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
