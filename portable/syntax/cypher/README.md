# Cypher

`cypher` is a `Mode[State]`. The state is where the next line starts: in
code, inside a `/* */` comment, or inside a string opened on an earlier line
(Cypher strings may contain line breaks).

- Clause and operator keywords (`MATCH`, `WHERE`, `AND`, `STARTS WITH`,
  `IS NULL`, ...) are case-insensitive keywords, as are `true`, `false` and
  `null`. Only reserved words are keywords: `label`, `name` and the other
  words of administration commands stay names.
- Node labels and relationship types after `:`, and after `|`, `&` or `!`
  in a label expression, are types: `(p:Person)`, `[:KNOWS]`,
  `n:Admin|Owner`.
- A name after `.` is a property, and so is a map key before `:`. A name
  before `:` is a key when the innermost bracket on the line is `{` and the
  name follows `{` or `,`, or when a space follows the `:` and no `(` or `[`
  is open; otherwise it is a variable before a label, as in `(n:Person)` or
  `WHERE n:Admin`. The bracket context is per line, which keeps the state
  small; a multi-line map still reads correctly because its keys are written
  `key: value`.
- A name before `(` is a function, built in when Cypher defines it
  (`count`, `collect`, `size`, ...); a procedure such as `db.labels()` is a
  plain function. Other names and `$param` are variables, and a
  backtick-quoted name is a name.
- Numbers (`0x1F`, `1.5e3`, `.5`) are numbers; `..`, `->`, `<-`, `=~`, `+=`
  and the arithmetic and comparison signs are operators; brackets, `,`, `;`,
  `:` and `.` are punctuation.

## Comparison with the CodeMirror mode (210 of 462 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 58 | Brackets, `,`, `;` and `.` are typed |
| type+builtin → function+builtin | 28 | `collect(...)` and the like are built-in functions; CodeMirror's `builtin` maps to a type |
| variable+builtin+readonly → type | 26 | A label after `n:` is a type; CodeMirror styled `n:Person` as one `atom` |
| variable+builtin+readonly → property | 21 | A map key is a property; CodeMirror styled `name:` as an `atom` |
| variable → property | 16 | A name after `.` is a property |
| gap → operator | 15 | Pattern arrows, `*`, `..` and comparisons are operators |
| variable → number | 15 | Numbers are numbers; CodeMirror styled them `variable` |
| variable → comment | 14 | `/* */` comments, which CodeMirror did not know |
| variable+builtin+readonly → punctuation | 11 | The `:` before a label or after a map key is punctuation |
| keyword → variable | 10 | `label` after `YIELD` is a name; CodeMirror listed it as an administration keyword |
| variable → type | 8 | A relationship type after `[:` is a type |
| keyword → property | 8 | `name` after `.` is a property, not a keyword |
| type+builtin → function | 6 | `db.labels()` calls a procedure, not the built-in `labels` function |
| variable+declaration → keyword | 6 | `AND` and `NOT` are keywords; CodeMirror styled them `def` |
| variable+builtin+readonly → variable | 5 | The variable before a label is a variable |
| gap → comment | 2 | The `*` of `/* */`, as above |
| variable → punctuation | 2 | The `:` of `[:REL]` |
| gap → number | 1 | The `.` of `1.5e3`; CodeMirror split the number |
