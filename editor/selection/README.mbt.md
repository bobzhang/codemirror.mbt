# Document positions

A position has a zero-based line and a column measured in UTF-16 code units.
The browser editor uses these same positions for selections and document edits.
Cursor affinity distinguishes the two sides of a wrap or bidirectional boundary
at the same text offset.

```mbt check
///|
test {
  let pos = @selection.Pos::new(2, "a😀".length())
  assert_eq((pos.line(), pos.ch()), (2, 3))
}
```

A `Replacement` maps positions through a single edit. Its endpoints are in the
original document. Supply the inserted text as lines, including empty lines.

```mbt check
///|
test {
  let from = @selection.Pos::new(0, 1)
  let edit = @selection.Replacement::new(from, from, ["", "😀"])
  let caret = edit.map_pos(from)
  assert_eq((caret.line, caret.ch), (1, 2))
}
```

Use `edit.map_range(range)` to move both ends of a selection. To merge multiple
ranges, pass their array and its primary index to `normalize_ranges_in_place`.
It sorts and compacts the same array and returns the new primary index.
An invalid primary index returns `None` and leaves the array untouched.
