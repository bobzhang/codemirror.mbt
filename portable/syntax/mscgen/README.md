# Mscgen, Xù and MsGenny

`mode(dialect~)` is Mscgen message sequence charts as a `Mode[State]`, with
the Xù and MsGenny dialects fixed when the mode is built; `tokenizer` is
Mscgen erased. The registry names them `mscgen` (and `msc`), `xu` and
`msgenny`.

Arcs (`->`, `=>>`, `-x`, `---`, `...`) are operators. `msc`, the box kinds
and Xù's inline expressions (`alt`, `loop`) are keywords, chart options
(`hscale`, `arcgradient`) are properties, attributes inside `[...]` are
attributes, entity names are variables, and `on`, `off`, `true`, `false`
and `auto` are built-in constants. Strings escape `\"`. MsGenny has no
attribute lists; its unquoted `: label` text up to `,` or `;` is a string.
The state is whether an attribute list is open, and whether a line starts
in a block comment or a string.

## Comparison with CodeMirror

Mscgen and Xù: 216 of 269 units agree. MsGenny: 148 of 269.

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → property | 17 | Chart options are properties |
| gap → variable | 12 (MsGenny 64) | Entity names. MsGenny has no attribute lists, so CodeMirror left the sample's `[label=...]` unstyled; here those names are variables |
| keyword → operator | 12 | Arcs are operators |
| gap → punctuation | 12 (MsGenny 28) | `,`, `;` and, in MsGenny, the sample's brackets |

CodeMirror styled unknown text `base`, which maps to nothing; it splits
`"1.5"` into two string tokens, which compare equal. The modes also differ
where the sample has no example: `x-` arcs, escaped quotes, MsGenny labels,
and an attribute list that continues across lines.
