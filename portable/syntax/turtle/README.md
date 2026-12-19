# Turtle

`turtle` is a `Mode[State]`. It follows the RDF scheme of
[N-Triples](../ntriples/README.md): an IRI, written `<...>` or as a prefixed
name, is a link, except in predicate position, where it is a property. A
prefixed name `ex:Thing` splits into its prefix `ex:`, which is meta, and its
local part, which is the link or property.

- `@prefix`, `@base`, SPARQL-style `PREFIX` and `BASE`, and `a` in predicate
  position are keywords. So are `true` and `false`.
- Blank nodes (`_:b1`) are variables; `[`, `]`, `(`, `)`, `;`, `,` and `.`
  are punctuation.
- Literals are strings with escapes, `"""` and `'''` strings span lines,
  numbers (`12.50`, `-1.5e3`, `.5`) are numbers, language tags are meta and
  `^^` is an operator before a datatype link.
- Bare words that are not Turtle are plain text.

The state is where the next term stands: a subject, a predicate, an object or
a directive's arguments. `;` moves to a predicate, `,` to an object and `.`
to a subject; `[` opens a predicate list. After `]` or the last `)`, the next
term can only be a predicate (the blank node or collection was a subject), so
the state counts open collections but needs no stack. It also holds the
quote of a long string left open.

## Comparison with the CodeMirror mode (21 of 110 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → link | 21 | An IRI is a link; CodeMirror styled it `atom` |
| type → meta | 14 | The prefix of a prefixed name is meta, colon included |
| keyword → property | 13 | A predicate's local part is a property; CodeMirror styled it `keyword` |
| comment → link | 9 | A subject or object's local part is a link; CodeMirror styled capitalized names as comments |
| gap → punctuation | 9 | `;`, `.`, `(` and `)` are typed |
| meta → keyword | 8 | `@prefix` and `a` are keywords |
| operator → meta | 7 | The `:` of a prefixed name belongs to its prefix |
| comment → gap | 5 | `Upper` in `[ ex:p Upper ]` is not a Turtle term |
| keyword → meta | 3 | `@en` is a language tag |
