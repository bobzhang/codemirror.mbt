# CodeMirror for MoonBit

`bobzhang/codemirror` provides the browser editor, JavaScript bindings, CSS,
themes, and CodeMirror 5 language-mode adapters. Its JavaScript bundle exposes
`window.CodeMirror`. Build it with `moon build bundle --target js`.

The editor depends on `bobzhang/codemirror-lang` for portable tokenization.
The [workspace README](https://github.com/bobzhang/codemirror.mbt#readme)
provides installation instructions, examples and the browser test setup.

`bobzhang/codemirror/text` provides a standalone document on JavaScript,
Native and Wasm-GC. Create it with `Document::new(text)`, then use `get_line`,
`get_value` or `get_range`. Line numbers start at zero. Columns are UTF-16
offsets. An offset inside a surrogate pair resolves to the start of the
character. Input accepts CR, LF and CRLF. Output uses LF by default.

Use `doc.replace_range(text, from, to~)` to replace a range or omit `to` to
insert. Reversed endpoints are accepted. The standalone document stores an
array of lines. An edit that changes the line count moves the following line
references. The browser keeps its existing line tree.

A standalone document starts with one cursor at the beginning. Use
`doc.set_selection(anchor, head~)` to select text in either direction, or
`doc.set_selection(pos)` to place the cursor. After a replacement,
`doc.selection()` gives the updated anchor and head. An endpoint within the
replaced range, including either edge, moves to the end of the inserted text.

Read the selected text with `doc.get_selection()`. Use
`doc.replace_selection(text)` to type at the cursor or replace a selection.
An empty string deletes the selection.

`doc.undo()` and `doc.redo()` restore both text and selection. Each call to
`replace_range` or `replace_selection` is one undo step, except an empty
insertion. Moving the cursor preserves redo. A new edit discards redo.
The default history retains 200 edits. Use `Document::with_undo_depth(text, depth)`
to set the limit, or use zero to disable recording.
