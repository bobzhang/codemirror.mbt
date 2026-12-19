# N-Triples

`ntriples` is a `Mode[Unit]`. Every statement is one line,
`subject predicate object [graph] .`, and no token crosses a line end, so
there is no state. It also reads N-Quads, whose fourth term is a graph.

The RDF modes (N-Triples, Turtle, SPARQL) share one scheme:

- An IRI is a link, except in predicate position, where it is a property:
  the predicate of a triple names a property, whichever way it is written.
- Blank nodes (`_:b1`) are variables.
- Literals are strings, with `\t`, `\"` and `\uXXXX` escapes typed as
  escapes. A language tag (`@en-GB`) is meta; `^^` is an operator and the
  datatype IRI after it is a link.
- `.` is punctuation.

## Comparison with the CodeMirror mode (12 of 135 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → property | 56 | The predicate IRI is a property; CodeMirror styled every IRI `variable` |
| variable → link | 51 | Subject, object and datatype IRIs are links |
| type+builtin → variable | 8 | Blank nodes are variables; CodeMirror styled them `builtin`, which maps to a type |
| string → meta | 3 | `@en` is a language tag, not part of the string |
| gap → punctuation | 3 | The statement's `.` is typed |
| variable → operator | 2 | `^^` is an operator; CodeMirror folded it into the datatype IRI |
