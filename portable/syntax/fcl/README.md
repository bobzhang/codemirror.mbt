# FCL

The Fuzzy Control Language of IEC 61131-7 as a `Mode[State]`, registered as
`fcl`. FCL is case-insensitive.

## State

`State` is `Code` or `Comment` for an open `(* ... *)` or `/* ... */`
comment; either closes at `*)` or `*/`, as in CodeMirror. CodeMirror's mode
also kept a block stack for indentation, which is not part of a mode here.

## Tags

| Construct | Tag |
| --- | --- |
| `FUNCTION_BLOCK`, `VAR_INPUT`, `END_VAR`, `TERM`, `RULE`, `IF`, `IS`, `THEN` and the other reserved words | keyword |
| The name after `FUNCTION_BLOCK` | type+declaration |
| The name after `TERM` or `RULEBLOCK`, and a name before `:` (in `VAR` blocks) | variable+declaration |
| `REAL` | type+builtin |
| `COG`, `MAX`, `MIN` and the other methods | variable+builtin+readonly |
| `(`, `)`, `,` and `;` | punctuation |
| `:=`, `:`, `..` | operator |

## Comparison with CodeMirror (141 of 165 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → punctuation | 9 | `;`, `(`, `,` and `)`; CodeMirror styled unknown characters `variable` |
| variable → variable+declaration | 5 | `x :` in a `VAR` block, `TERM low` and `RULEBLOCK r` |
| variable → type+declaration | 4 | `FUNCTION_BLOCK test` |
| variable+builtin+readonly → type+builtin | 4 | `REAL` is a type |
| variable → number | 2 | The `0` of `(0,` and the `1` of `(1,`: CodeMirror read `(0` as one word |
