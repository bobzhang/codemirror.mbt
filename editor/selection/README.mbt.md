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
