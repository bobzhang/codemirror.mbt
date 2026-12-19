# SAS

`mode()` is SAS as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `sas`.

## State

SAS is a sequence of statements ending in `;`, which may span lines, so
`Code`, `BlockComment` (inside `/* */`) and `Quoted` (inside a string)
carry a `Statement`: whether the next token starts a statement, whether
the statement's keyword takes `name=` options, and what the next name
means (data sets after `data`, the procedure after `proc`, the macro after
`%macro`). So `proc print` followed by `data=work.out;` on the next line
still reads `data=` as an option. `StarComment` is inside a `*`, `**` or
`%*` comment statement, which ends at its `;` (CodeMirror ended it at the
line end). CodeMirror instead
tracked whether it was in a data step, a procedure or a macro, and used
those contexts to pick among its 800-word list; this mode needs none of
them.

## Within a line

- The first word of a statement is its keyword (`data`, `set`, `if`,
  `put`, `format`, `proc`, `run`, `libname`), unless `=` follows it,
  which makes the statement an assignment. `then` and `else` start a
  statement of their own, so `then put x` has a keyword after `then`.
- `data` declares its data sets, `proc` names a procedure (a built-in
  function), `%macro` declares a macro and `%let` a macro variable.
- `name=` in a statement that takes options (`proc`, `data`, `set`,
  `libname`, `options` and the like) is an option: attribute.
- Macro statements (`%let`, `%if`, `%do`, `%mend`) are keywords, macro
  functions (`%sysfunc`, `%eval`, `%str`) built-in functions, and other
  `%name`s macro calls. `&name` and `&name.` are variables.
- `date9.`, `best8.2` and `$char10.` are formats: types. `work.out` is a
  library and a data set.
- `eq`, `gt`, `and`, `in` and the other word operators are operators;
  `do`, `end`, `to`, `by` and `while` keywords; `_n_`, `_error_` and the
  other automatic names built-in variables. A name before `(` is a call.
- Strings use doubled quotes as escapes and keep a literal suffix
  (`'01jan2020'd`). `;`, `,`, `.` and parentheses are punctuation.

## Comparison with the CodeMirror mode (56 of 172 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → keyword | 29 | Statement keywords (`set`, `if`, `then`, `put`, `format`, `%let`); CodeMirror's `def` read as a declaration |
| type+builtin → keyword | 20 | `data`, `run`, `proc` and `%macro`; CodeMirror's `builtin` maps to a type |
| (gap) → variable | 12 | Variables CodeMirror left unstyled |
| (gap) → punctuation | 7 | `;` |
| variable → type | 6 | `date9.` is a format |
| variable → function+builtin | 5 | `proc print`: the procedure |
| variable+builtin+readonly → keyword | 5 | `%mend` |
| variable → variable+declaration | 4 | `data work.out` creates `work.out` |
| variable+declaration → variable | 4 | `data=work.out` refers to a data set |
| variable+declaration → attribute | 4 | `data=` is a procedure option |
| (gap) → variable+declaration | 3 | `out`, the data set being created |
| variable → function+declaration | 3 | `%macro foo` |
| variable+builtin+readonly → punctuation | 3 | `;` inside a macro, which CodeMirror styled `atom` |
| number → punctuation | 2 | The `.` of `work.out`; CodeMirror took it for a number |
| operator → punctuation | 2 | The parentheses of `foo(a)` |
| variable → punctuation | 2 | `.` and `;` |
| type+builtin → punctuation | 2 | The `;` of `run;` |
| variable+builtin+readonly → variable | 2 | The macro parameter `a` and the libref `x` |
| variable+builtin+readonly → variable+declaration | 1 | `%let b` defines `b` |
