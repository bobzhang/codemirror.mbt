///|
test "repeated newline appends grow the line array amortized" {
  let doc = Document::new("")
  let mut growths = 0
  for i in 0..<1024 {
    let before = doc.lines.capacity()
    doc.replace_range("\n", @selection.Pos::new(i, 0))
    if doc.lines.capacity() > before {
      growths += 1
    }
  }
  assert_eq(doc.line_count(), 1025)
  assert_true(growths < 64)
  doc.replace_range(
    "ok",
    @selection.Pos::new(0, 0),
    to=@selection.Pos::new(1024, 0),
  )
  assert_eq(doc.get_value(), "ok")
}

///|
test "history can delete and restore more text than fits in one JS string" {
  let line = "a".repeat(1024 * 1024)
  let doc = Document::new("")
  // Share immutable fixture lines to exercise the JS size limit in CI
  // without allocating half a GiB to construct the input.
  let last = doc.lines[0]
  doc.lines[0] = line
  doc.backing[0] = 0
  for _ in 1..<512 {
    doc.lines.push(line)
    doc.backing.push(0)
  }
  doc.lines.push(last)
  doc.backing.push(0)
  doc.replace_range(
    "",
    @selection.Pos::new(0, 0),
    to=@selection.Pos::new(512, 0),
  )
  assert_eq(doc.get_value(), "")
  doc.undo()
  assert_eq(doc.line_count(), 513)
  assert_eq(doc.get_line(0), Some(line))
  assert_eq(doc.get_line(511), Some(line))
  assert_eq(doc.get_line(512), Some(""))
  doc.redo()
  assert_eq(doc.get_value(), "")
}

///|
test "restored whole lines have independent backing for subsequent history" {
  let tail = "a small line that can be a JS substring"
  let doc = Document::with_undo_depth("x".repeat(1024) + "\n" + tail, 1)
  let p = (line, ch) => @selection.Pos::new(line, ch)
  doc.replace_range("", p(0, 0), to=p(1, 0))
  assert_true(doc.line_is_compact(0))
  doc.replace_range("", p(0, 0), to=p(0, tail.length()))
  doc.undo()
  assert_eq(doc.get_value(), tail)
  assert_true(doc.line_is_compact(0))
  doc.undo()
  assert_eq(doc.get_value(), tail)
}

///|
test "inserting or deleting a newline preserves the backing of complete owned lines" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let doc = Document::new("")
  doc.replace_selection("one")
  doc.replace_selection("\n")
  assert_true(doc.line_is_compact(0))
  doc.replace_selection("two")
  doc.replace_range("\n", p(1, 0))
  assert_true(doc.line_is_compact(2))
  doc.replace_range("", p(0, 3), to=p(2, 0))
  assert_eq(doc.get_value(), "onetwo")
  assert_true(doc.line_is_compact(0))
}

///|
test "undo releases a large paste from a surviving short line" {
  let original = "abcdefghijklmnopqrstuvwxyz"
  let doc = Document::with_undo_depth(original, 1)
  doc.replace_selection("x".repeat(64 * 1024))
  doc.undo()
  assert_eq(doc.get_value(), original)
  assert_true(doc.line_is_compact(0))
  doc.replace_selection("!")
  doc.redo()
  assert_eq(doc.get_value(), "!" + original)
}

///|
test "a newline reuses a whole input line and a large paste owns its short edge" {
  let large = "x".repeat(64 * 1024)
  let original = Document::new(large)
  original.replace_selection("\n")
  assert_eq(original.get_line(1), Some(large))
  assert_eq(original.backing[1], large.length())
  original.undo()
  assert_eq(original.get_value(), large)
  let pasted = Document::new("a")
  pasted.set_selection(@selection.Pos::new(0, 1))
  pasted.replace_selection(large)
  assert_true(pasted.line_is_compact(0))
  pasted.undo()
  assert_eq(pasted.get_value(), "a")
}

///|
test "splitting and joining a long line shares its source until a fragment is discarded" {
  let line = "a".repeat(3 * 8192)
  let doc = Document::new(line)
  let p = (l, ch) => @selection.Pos::new(l, ch)
  for _ in 0..<4 {
    doc.replace_range("\n", p(0, 8192))
    assert_eq(doc.backing[0], line.length())
    assert_eq(doc.backing[1], line.length())
    doc.replace_range("", p(0, 8192), to=p(1, 0))
    assert_eq(doc.get_value(), line)
    assert_eq(doc.backing[0], line.length())
  }
  doc.replace_range("\n", p(0, 8192))
  doc.replace_range("", p(0, 2048), to=p(1, 16384))
  assert_eq(doc.get_value(), "a".repeat(2048))
  assert_true(doc.line_is_compact(0))
}

///|
test "undoing a join and a paste releases the discarded paste from both lines" {
  let a = "a".repeat(40)
  let b = "b".repeat(40)
  let doc = Document::with_undo_depth(a + "\n" + b, 2)
  let p = (l, ch) => @selection.Pos::new(l, ch)
  doc.replace_range("x".repeat(65536), p(1, 40))
  doc.replace_range("", p(0, 40), to=p(1, 0))
  doc.undo()
  doc.undo()
  doc.replace_range("!", p(1, 40))
  assert_eq(doc.get_value(), a + "\n" + b + "!")
  assert_true(doc.line_is_compact(0))
  assert_true(doc.line_is_compact(1))
}

///|
test "replaying a multiline insertion keeps the source size stable" {
  let original = "x".repeat(65536)
  let doc = Document::new(original)
  doc.replace_range("x\ny", @selection.Pos::new(0, 32768))
  for _ in 0..<32 {
    doc.undo()
    assert_eq(doc.get_value(), original)
    doc.redo()
    assert_eq(doc.backing[0], original.length())
    assert_eq(doc.backing[1], original.length())
  }
}
