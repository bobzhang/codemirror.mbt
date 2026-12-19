# TTCN-3 configuration files

`mode()` is TITAN's runtime configuration files as a `Mode[State]`;
`tokenizer` is it erased. The registry names it `ttcn-cfg`.

A `[SECTION]` header is a heading in punctuation brackets. The option and
external-command names the runtime defines are keywords, and other names
before `:=` or `=` are properties. Logging mask values (`TTCN_ERROR`,
`LOG_ALL`, `MATCHING_DONE`) are built-in constants. Comments are `#`, `//`
and `/* */`. Block comments and strings may span lines.

## Comparison with CodeMirror (45 of 87 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| deleted → variable+builtin+readonly | 19 | Mask values are constants; CodeMirror styled them `negative` |
| number → heading | 14 | Section names are headings (CodeMirror: `number`) |
| number → punctuation | 4 | A section header's brackets |
| punctuation → operator | 4 | `:=` is one operator |
| variable → punctuation | 1 | The `.` of `Foo.tc` |
