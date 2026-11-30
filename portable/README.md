# CodeMirror language modes for MoonBit

This module provides syntax highlighting on JavaScript, Native and Wasm-GC.
Import `bobzhang/codemirror-lang/modes/diff` to tokenize a unified diff.
`tokenize` returns one array of spans per line. Each span has a style and
half-open UTF-16 offsets into the original line.

```moonbit
let lines = @diff.tokenize("+hello\r\n")
let first = lines[0][0] // offsets 0..6, style Some("positive")
```

The [Go mode](modes/go/README.mbt.md) provides incremental highlighting and
indentation through `bobzhang/codemirror-lang/modes/go`. Its `tokenize_spans`
function returns the same span type as the diff mode.

## Enum constructors in existing editor packages

A re-exported enum keeps its type identity. When using an existing editor
package, include the enum name in expressions and patterns. For example,
change `@javascript.TypeScript` to `@javascript.Dialect::TypeScript`.
Values can be passed directly to the corresponding language-library API.
The same rule applies to `@css.KeywordGroup`.
