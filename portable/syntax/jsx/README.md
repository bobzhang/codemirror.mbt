# JSX and TSX

`mode(typescript~)` builds JSX, or TSX with `typescript=true`, as a
`Mode[State]`. Registered names: `jsx`, `tsx`.

JSX and JavaScript embed each other mid-line. The state is a stack of
layers:

- a JavaScript layer holds `@javascript.State`;
- a tag layer is inside `<...>`;
- a children layer is between tags.

`@javascript.run` stops at a `<` where an expression may start, the same
place it would read a regular expression, and the element goes on top
until its outermost tag closes. The JavaScript state then continues as
after an operand. A `{` in a tag or among children starts a fresh
JavaScript layer, which stops at its matching `}`. In TSX, `<T,>(` and
`<T extends U>(` are type parameters, not elements.

The host composes the typed JavaScript state instead of an erased
`TokenizerState` run through `TokenSink::embed`. `embed` runs a guest
over a slice whose end the host already knows. Here only the guest knows
where it ends: JavaScript decides which `<` opens an element, and which
`}` closes an expression.

| Construct | Tag |
| --- | --- |
| `<`, `</`, `>`, `/>` and tag names, including `Child.Item` | `tag` |
| Attribute names | `attribute` |
| Attribute strings | `string` |
| `&amp;` and other character references | `escape` |
| `{` and `}` of expression containers, `=` | `punctuation` |
| Text | gap |

## Comparison with CodeMirror

Every difference below is intended. The JavaScript and TypeScript groups
are explained in `../javascript/README.md`.

### JSX (317 of 397 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 49 | Brackets, expression braces, `=`, `,` and `;` |
| variable → function | 16 | A name before `(` is a call |
| variable+declaration → function+declaration | 7 | The name after `function` is a function |
| variable+builtin+readonly → escape | 5 | `&amp;` is a character reference |
| meta → operator | 3 | Spread `...` |

### TSX (229 of 367 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 74 | As above |
| type → type+builtin | 28 | Primitive types are built in |
| property → function | 14 | Method calls |
| variable+declaration → function+declaration | 7 | The name after `function` |
| variable → variable+declaration | 6 | Parameters of arrow functions and function types; CodeMirror missed them inside JSX expressions |
| variable+declaration → type+declaration | 5 | Interface names are types |
| meta → operator | 3 | Spread `...` |
| keyword → operator | 1 | The `*` of `import * as` |

## Indentation

Not yet. Upstream's jsx mode indents its JavaScript parts with
javascript.js's indentation, which `../javascript` now ports, and its
elements with xml.js's, which has no native port yet. JSX and TSX get
indentation once XML's indenter is ported (phase 7 of
`docs/native-indentation-plan.md`); until then the editor keeps the
previous line's indentation.

