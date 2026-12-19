# WebAssembly text format

`mode()` is the WebAssembly text format as a `Mode[Int]`; `tokenizer` is
the same mode erased. `languages` knows it as `wast` and `wat`.

## State

The depth of open `(; ;)` block comments, which nest in the specification;
0 is code. CodeMirror did not nest them. Strings and `;;` comments end with
their line.

## Within a line

- Parentheses are punctuation.
- A keyword token (`module`, `func`, `local.get`, `i32.add`, `offset`) is
  a keyword, except the value and reference types (`i32`, `f64`, `v128`,
  `funcref`, `externref`), which are built-in types. CodeMirror matched a
  fixed opcode list; any keyword token is accepted here.
- An `$identifier` takes its meaning from the keyword before it: after
  `func` a declared function, after `call` and `ref.func` a function,
  after `type` a type (declared when a definition follows), after `param`,
  `local`, `global`, `memory`, `table` and the labels of `block`, `loop`
  and `if` a declared variable. Otherwise it is a variable.
- Numbers include `nan:0x…`, `inf`, hex floats and `_` separators;
  `offset=4` splits into keyword, operator and number.
- Escapes in strings (`\n`, `\00`, `\u{…}`) are `escape`.

## Comparison with the CodeMirror mode (261 of 382 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| (gap) → punctuation | 54 | Parentheses |
| variable+builtin+readonly → type+builtin | 34 | `i32`, `f64` and `funcref` are types; CodeMirror's `atom` read as a constant |
| variable → function+declaration | 10 | `(func $add` |
| variable → variable+declaration | 10 | `(param $a`, `(memory $mem`, `(global $g` |
| string → escape | 5 | `\00\n` |
| variable → type | 3 | `(type $t0)` refers to a type |
| variable → type+declaration | 3 | `(type $t0 (func …))` defines it |
| variable → function | 2 | `(start $f)` refers to a function |
