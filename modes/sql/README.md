# SQL

The editor and the standalone tokenizer share a MoonBit scanner for SQL and its
thirteen additional built-in dialects. Select a dialect with
`State::new(dialect=PostgreSql)` or `tokenize(query, dialect=MySql)`.
A state retains strings, nested comments and bracket indentation across lines.
Standalone token spans use half-open UTF-16 offsets on Unicode scalar boundaries.

The browser adapter also accepts CodeMirror SQL mode objects with custom keyword
tables, character-class regular expressions and token hooks. Hooks can consume
input and return a style, `null`, or `false` to resume the built-in rules.
The browser adapter preserves the existing MoonBit editor behavior for plain
keyword objects (read when the mode is created) and custom hooks that assign
`state.tokenize` (the scanner retains its own continuation).
