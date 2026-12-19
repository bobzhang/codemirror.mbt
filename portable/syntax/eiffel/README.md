# Eiffel

`mode()` is Eiffel as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `eiffel` and `e`.

## State

`Code`, `Continued` for a quoted string whose line ends with `%` (it
resumes after a `%` on the next line), or `Verbatim(closer~)` for a
verbatim string `"[` … `]"` or `"{` … `}"`, whose closer includes any
identifier between the quote and the bracket (`"xyz[` … `]xyz"`).
CodeMirror instead carried any unterminated literal to the next line.

## Within a line

- Keywords compare case-insensitively, as Eiffel does. `True`, `False` and
  `Void` are keywords; `Current`, `Result` and `Precursor` are built-in
  variables.
- Names in capitals are classes: types. A name after `.` is a feature:
  property. Other names are variables.
- `%` escapes in strings and characters (`%"`, `%N`, `%/65/`) are
  `escape`. Numbers take `0x`, `0b`, `0c`, `_` separators and reals;
  `1 |..| 10` keeps `|..|` as one operator.
- `<<` and `>>` around manifest arrays, brackets, `:`, `;`, `,` and `.`
  are punctuation; `:=`, `/=`, `~`, `..` and arithmetic are operators.
  `--` starts a comment.

## Comparison with the CodeMirror mode (99 of 122 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → type | 12 | Class names are types |
| keyword → variable+builtin | 6 | `Result` is an entity, not a keyword |
| string → escape | 2 | `%"` |
| (gap) → punctuation | 2 | `:` |
| tag → number | 1 | CodeMirror split `0x1F` before the `F` |

## Not covered

Feature names in a `feature` clause are not marked as declarations.
