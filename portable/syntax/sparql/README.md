# SPARQL

`sparql` is a `Mode[State]` for SPARQL 1.1 queries and updates. Terms follow
the RDF scheme of [Turtle](../turtle/README.md): an IRI is a link, except in
predicate position, where it is a property, and a prefixed name's `prefix:` is
meta.

- Keywords are case-insensitive. `a`, `true`, `false` and `UNDEF` are
  keywords too.
- `?x` and `$x` are variables, and so are blank nodes.
- Built-in functions (`COUNT`, `STR`, `REGEX`, ...) are functions with the
  builtin modifier. A prefixed name called with `(` in an expression, as in
  `ex:score(?x)` or `xsd:integer(?y)`, is a function.
- Literals, numbers, language tags and `^^` are as in Turtle; `"""` and `'''`
  strings span lines. Operators, including the property path operators
  `/ | ^ * + ?`, are operators; brackets, `,`, `;` and `.` are punctuation.

The state follows the query across lines: whether the next term is in a
clause (the prologue, `SELECT`, solution modifiers), a triple's subject,
predicate or object, a `FILTER`/`BIND`/`HAVING` expression or a `VALUES`
block. It also holds how deep the expression's parentheses and the `{ }`
groups are, the parentheses open in a triple pattern (a bit each: property
path group or collection), and the quote of a long string left open. After
`/` or `|` in a path the next term is a predicate again. A `{` inside an
expression (`FILTER NOT EXISTS { ... }`) opens a group, and the expression
ends with it.

## Comparison with the CodeMirror mode (90 of 142 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → link | 26 | IRIs and the local part of a subject or object are links; CodeMirror styled both `atom` |
| variable+builtin+readonly → meta | 12 | The prefix `ex:` is meta, in declarations and prefixed names alike |
| type+builtin → function+builtin | 5 | `COUNT` is a built-in function; CodeMirror's `builtin` maps to a type |
| variable+builtin+readonly → property | 5 | A predicate's local part is a property |
| variable → number | 3 | Numbers are numbers; CodeMirror styled them `variable` |
| type+builtin → keyword | 1 | `a` is a keyword |
