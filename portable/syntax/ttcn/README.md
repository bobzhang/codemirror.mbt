# TTCN-3

`mode()` is TTCN-3, with the TITAN preprocessor's `#` lines, as a
`Mode[State]`; `tokenizer` is it erased. The registry names it `ttcn`,
`ttcn3` and `ttcnpp`.

Reserved words, `@try`-style modifiers and the template matching words are
keywords. The predefined conversion functions and the timer, port,
component and verdict operations (`t.start`, `p.send`, `setverdict`) are
built-in functions. Verdicts, booleans, `null` and `omit` are built-in
constants, and so are predefined macros (`%definitionId`). The name a
definition introduces is a declaration: a function, test case or altstep; a
type after `type` and its kind; a variable, constant, template or timer
after its type; a module. A preprocessor line is meta. `:=`, `->` and `..`
are operators. Strings escape with `\` and `""`, and a bitstring, hexstring
or octetstring takes its `B`, `H` or `O` suffix. Block comments and strings
may span lines.

## Comparison with CodeMirror (143 of 189 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → function+builtin | 19 | Timer, port and verdict operations are built-in functions; CodeMirror's `def` maps to a declaration |
| variable+builtin+readonly → meta | 14 | A preprocessor line is meta (CodeMirror: `atom`) |
| string → variable+builtin+readonly | 4 | `pass` is a verdict constant, not a string |
| variable → meta+declaration | 3 | The module name |
| variable → function+declaration | 2 | The test case `tc` |
| variable → variable+declaration | 2 | The names `var` and `timer` declare |
| punctuation → operator | 1 | `:=` is one operator |
| variable → type+declaration | 1 | The record type `R` |
