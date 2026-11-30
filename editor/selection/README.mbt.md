# Text selections

The browser editor uses this package to sort and merge ranges and to move their
endpoints through text edits. Positions use a line number and a UTF-16 column.
The primary index refers to the input order. A range keeps its selection
direction through its anchor and head.

```mbt check
///|
test {
  let pos = @selection.Pos::new(0, 4)
  let cursors = @selection.simple_selection(pos)
  // Insert a newline and an emoji at the cursor.
  let moved = cursors.after_replace(pos, pos, ["", "😀"])
  let head = moved.primary().head
  assert_eq((head.line, head.ch), (1, 2))
}
```
