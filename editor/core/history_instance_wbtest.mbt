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
