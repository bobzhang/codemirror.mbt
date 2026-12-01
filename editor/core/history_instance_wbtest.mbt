///|
test "reopening a persisted history ignores numeric view IDs reused by another session" {
  let first_id = next_doc_id.val
  let root = Doc::new("aaa\nbbb")
  let _ = root.linked_doc(from=1, to=2, shared_hist=true)
  let p = (l, c) => Pos::new(l, c)
  root.replace_range("XY", p(0, 2), to=p(1, 1))
  root.replace_range("Z", p(0, 0), to=p(0, 4))
  let (done, undone) = root.get_history()
  next_doc_id.val = first_id
  let reopened = Doc::new(root.get_value())
  let mirror = reopened.linked_doc(shared_hist=true)
  reopened.set_history(done, undone)
  reopened.undo()
  assert_eq(reopened.get_value(), "aaXYbb")
  assert_eq(mirror.get_value(), reopened.get_value())
}

///|
test "an attached view can measure both endpoints of a restored fold" {
  let root = Doc::new("aa\nbb\ncc")
  let _ = root.mark_text(
    Pos::new(0, 0),
    Pos::new(1, 2),
    options=MarkOptions::new(shared=true, collapsed=true, inclusive_left=true),
  )
  root.set_value("u\nv\nw")
  let child = root.linked_doc(shared_hist=true)
  let saved = root.history.done.filter_map(event => {
      if event is Changes(group) {
        Some(group.changes[0])
      } else {
        None
      }
    })[0]
  let edit = { ..saved.to_change(), full: false, }
  let spans = merge_old_spans(child, saved, None, edit, clip_left=false)
  update_doc(
    child,
    edit,
    spans,
    Some(line => if line_is_hidden(child, line) { 0.0 } else { 1.0 }),
  )
  assert_eq(child.get_value(), "aa\nbb\ncc")
  assert_eq(child.get_all_marks().length(), 1)
  assert_eq(child.get_line_handle(1).unwrap().height, 0.0)
}
