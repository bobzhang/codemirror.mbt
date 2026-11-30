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

`Pos::clip` bounds a cursor to a document. It looks up at most one line and
keeps the original position, including cursor affinity, when the coordinates
are already valid.
For a tree-backed document, look up the nearest valid line and pass its number
and UTF-16 length to `clip_to_line`. The browser editor uses this path.

```mbt check
///|
test {
  let lines = ["a😀", "b"]
  let end = @selection.Pos::new(8, -1).clip(lines)
  assert_eq((end.line, end.ch), (1, 1))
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

Use `pos_from_index` and `index_from_pos` to convert between UTF-16 offsets
and line/column positions. Both functions accept an array of lines and default
to line zero and LF. With CRLF, the offset between CR and LF maps to the
preceding line end.

```mbt check
///|
test {
  let lines = ["a😀", "b"]
  let pos = @selection.pos_from_index(
    lines,
    5,
    first_line=7,
    line_separator="\r\n",
  )
  assert_eq((pos.line, pos.ch), (8, 0))
  assert_eq(
    @selection.index_from_pos(lines, pos, first_line=7, line_separator="\r\n"),
    5,
  )
}
```
