# DTD

`mode()` is XML document type definitions as a `Mode[State]`; `tokenizer` is
it erased. The registry names it `dtd`.

Markup declarations often span lines, so the state holds the open
declaration and which of its parts comes next, beside the comment,
processing instruction or quoted literal a line may start in.
`<!ELEMENT`-style openers and `#REQUIRED`-style words are keywords. The
declared element is a tag declaration and the elements of a content model
are tags. An attribute list names its element (tag), then each attribute
(attribute), its type (built-in type, or an enumeration of variables) and
its default. An entity's or notation's name is a variable declaration, and
`%name;` and `&name;` references are variables, inside literals too. `>`,
brackets, parentheses and `,` are punctuation; `|`, `?`, `*`, `+` and the
`%` of a parameter entity are operators.

## Comparison with CodeMirror (101 of 139 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 12 | `[`, `(`, `,`, `)` and the closing `>` are punctuation |
| variable+builtin+readonly → keyword | 9 | `#REQUIRED` is a keyword (CodeMirror: `atom`) |
| tag → type+builtin | 5 | `CDATA` is an attribute type |
| tag → tag+declaration | 4 | The element `<!ELEMENT note` declares |
| tag → variable+declaration | 3 | The entity `<!ENTITY % ent` declares |
| tag → attribute | 2 | `id` in an attribute list is an attribute |
| gap → operator | 2 | The `?` and `+` occurrence indicators |
| number → operator | 1 | The `%` of a parameter entity declaration |

The DTD also differs where the sample has no example: `#PCDATA`, `EMPTY`,
`SYSTEM`, `PUBLIC` and `NDATA` are keywords; references inside literals are
variables; in a conditional section (`<![INCLUDE[ ... ]]>`), `<![` and
`INCLUDE` or `IGNORE` are keywords and the brackets punctuation.
Indentation, which CodeMirror's mode computed, is not part of a mode.
