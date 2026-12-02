///|
test "browser and standalone documents read the same ranges at scalar boundaries" {
  let input = "a😀\r\n\r尾\nz\n"
  let standalone = @text.Document::new(input)
  let browser = @model.Doc::new(input, first_line=8)
  for (line, ch) in [(-1, 20), (0, -1), (0, 1), (0, 3), (1, 8), (3, 0), (8, 0)] {
    for (end_line, end_ch) in [(-1, 0), (0, 1), (0, 3), (2, 1), (3, 20), (8, 0)] {
      assert_eq(
        browser.get_range(
          @selection.Pos::new(line + 8, ch),
          @selection.Pos::new(end_line + 8, end_ch),
          line_sep="|",
        ),
        standalone.get_range(
          @selection.Pos::new(line, ch),
          @selection.Pos::new(end_line, end_ch),
          line_sep="|",
        ),
      )
    }
  }
  let half = browser.get_range(
    @selection.Pos::new(8, 1),
    @selection.Pos::new(8, 2),
  )
  assert_eq(half.length(), 1)
  assert_true(half[0].is_leading_surrogate())
}

///|
test "raw JS code units do not move a neighbouring scalar boundary" {
  let source = @model.Doc::new("😀")
  let low = source.get_range(
    @selection.Pos::new(0, 1),
    @selection.Pos::new(0, 2),
  )
  let doc = @text.Document::new("A" + low + "B")
  assert_eq(
    doc.get_range(@selection.Pos::new(0, 0), @selection.Pos::new(0, 1)),
    "A",
  )
  let raw = @model.Doc::new("abcdef")
  assert_eq(
    @model.get_between(
      raw,
      @selection.Pos::new(0, -2),
      @selection.Pos::new(0, 4),
    ),
    ["cd"],
  )
}

///|
test "a selection stays on a scalar boundary when an edit joins JS surrogate halves" {
  let p = ch => @selection.Pos::new(0, ch)
  let raw = @model.Doc::new("😀")
  let high = raw.get_range(p(0), p(1))
  let low = raw.get_range(p(1), p(2))
  let doc = @text.Document::new(high + "x" + low + "!")
  doc.set_selection(p(2), head=p(1))
  doc.replace_range("", p(1), to=p(2))
  assert_eq(doc.get_value(), "😀!")
  assert_true(doc.selection().anchor == p(0))
  assert_true(doc.selection().head == p(0))
  doc.undo()
  assert_eq(doc.get_value(), high + "x" + low + "!")
  assert_true(doc.selection().anchor == p(2))
  assert_true(doc.selection().head == p(1))
  doc.redo()
  assert_eq(doc.get_value(), "😀!")
  assert_true(doc.selection().empty() && doc.selection().head == p(0))
  doc.replace_range("a", doc.selection().head)
  assert_eq(doc.get_value(), "a😀!")
  assert_true(doc.selection().head == p(1))
}

///|
test "history preserves raw JS code units in both text fragments" {
  let p = ch => @selection.Pos::new(0, ch)
  let raw = @model.Doc::new("😀")
  let high = raw.get_range(p(0), p(1))
  let low = raw.get_range(p(1), p(2))
  let doc = @text.Document::new("a" + high + "b")
  doc.replace_range(low, p(1), to=p(2))
  doc.undo()
  assert_eq(doc.get_value(), "a" + high + "b")
  doc.redo()
  assert_eq(doc.get_value(), "a" + low + "b")
}

///|
test "tree and standalone documents agree through a sequence of multiline edits" {
  let input = "a😀z\n\nlast"
  let tree = @model.Doc::new(input)
  let text = @text.Document::new(input)
  let anchor = @selection.Pos::new(2, 2)
  let head = @selection.Pos::new(0, 1)
  tree.set_selection(anchor, head~)
  text.set_selection(anchor, head~)
  for
    (first, a, last, b, replacement) in [
      (0, 1, 0, 3, "中"),
      (0, 1, 0, 1, "A\r\n\nB"),
      (3, 0, 2, 0, ""),
      (1, 0, 2, 1, "Q\nR"),
      (-1, 0, 10, 0, ""),
      (0, 0, 0, 0, "x\r😀\r\n"),
      (2, 0, 0, 0, "\n"),
    ] {
    let from = @selection.Pos::new(first, a)
    let to = @selection.Pos::new(last, b)
    tree.replace_range(replacement, from, to~)
    text.replace_range(replacement, from, to~)
    assert_true(text.selection().anchor == tree.get_cursor(which="anchor"))
    assert_true(text.selection().head == tree.get_cursor())
    assert_eq(text.line_count(), tree.line_count())
    assert_eq(text.get_value(), tree.get_value())
    for n in 0..<text.line_count() {
      assert_eq(text.get_line(n), tree.get_line(n))
    }
  }
}

///|
test "browser and standalone documents agree on selected text and its replacement" {
  let p = (line, ch) => @selection.Pos::new(line, ch)
  let input = "ab\r\n\n😀cd"
  let browser = @model.Doc::new(input)
  let standalone = @text.Document::new(input)
  for
    (anchor, head, text) in [
      (p(2, 2), p(0, 1), "x\r\n😀"),
      (p(1, 2), p(1, 2), "!"),
      (p(0, 1), p(1, 3), ""),
      (p(0, 1), p(0, 1), ""),
    ] {
    browser.set_selection(anchor, head~)
    standalone.set_selection(anchor, head~)
    assert_eq(standalone.get_selection(), browser.get_selection())
    assert_eq(
      standalone.get_selection(line_sep="|"),
      browser.get_selection(line_sep="|"),
    )
    browser.replace_selection(text)
    standalone.replace_selection(text)
    assert_eq(standalone.get_value(), browser.get_value())
    assert_true(
      standalone.selection().anchor == browser.get_cursor(which="anchor"),
    )
    assert_true(standalone.selection().head == browser.get_cursor())
  }
}

///|
test "single document history agrees with separate browser editing operations" {
  let initial = "a😀\n\n尾z"
  let browser = @model.Doc::new(initial)
  let doc = @text.Document::new(initial)
  let compare = () => {
    assert_eq(doc.get_value(), browser.get_value())
    assert_true(doc.selection().anchor == browser.get_cursor(which="anchor"))
    assert_true(doc.selection().head == browser.get_cursor())
  }
  let anchor = @selection.Pos::new(2, 1)
  let head = @selection.Pos::new(0, 1)
  doc.set_selection(anchor, head~)
  browser.set_selection(anchor, head~)
  for (text, origin) in [("X\r\n🍐", "paste"), ("!", "typing")] {
    doc.replace_selection(text)
    browser.replace_selection(text, origin~)
    compare()
  }
  for _ in 0..<2 {
    doc.undo()
    browser.undo()
    compare()
  }
  for _ in 0..<2 {
    doc.redo()
    browser.redo()
    compare()
  }
}
