# TOML

`mode()` is TOML as a `Mode[State]`; `tokenizer` is it erased. The registry
names it `toml`.

Table headers (`[table]`, `[[array]]`) are headings with punctuation
brackets. Keys, bare, quoted and dotted, are properties. Values are strings
(with escapes in basic strings), numbers (integers in every base, floats,
`inf`, `nan`, and dates and times), and the keywords `true` and `false`. A
bare value that is none of these is invalid.

The state between lines is small and bounded:

| Field | What it holds |
| --- | --- |
| `string` | A multi-line basic (`"""`) or literal (`'''`) string left open |
| `depth` | How many arrays and inline tables are open |
| `tables` | One bit per open bracket: whether it is an inline table, which decides whether the next line starts with a key or a value |

Brackets deeper than 62 levels count as arrays.

## Comparison with CodeMirror (61 of 122 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → number | 20 | A date-time is a number; CodeMirror styled it `atom` |
| string → property | 11 | A quoted key is a key. CodeMirror took it for a value because the array on the line above left it in value position |
| variable+builtin+readonly → heading | 8 | A table name is a heading; CodeMirror styled the header `atom` |
| gap → operator | 7 | `=` is an operator |
| variable+builtin+readonly → punctuation | 6 | The brackets of a table header are punctuation |
| string → escape | 4 | `\"` in a basic string is an escape |
| variable+builtin+readonly → keyword | 4 | `true` and `false` are keywords, as in MoonBit |
| gap → punctuation | 1 | `,` in an array is punctuation |

TOML also differs where the sample has no example:

- Multi-line strings (`"""`, `'''`) span lines, with escapes and line-ending
  backslashes in basic ones. CodeMirror ended every string at the line end.
- Inline tables: keys inside `{...}` are properties, also after a `,`.
- Hexadecimal, octal and binary integers, underscores, `inf`, `nan`, local
  dates and times, and a date and time separated by a space are numbers.
- A bare value that is not a number, a date or a boolean is invalid; it was
  plain.
