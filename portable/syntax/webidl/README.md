# Web IDL

`mode()` is Web IDL as a `Mode[State]`; `tokenizer` is it erased. The
registry names it `webidl` and `web-idl`.

Block comments and extended-attribute lists (`[Exposed=Window,
SecureContext]`) may span lines, and the state records both. Extended
attribute names are meta. The name a definition introduces (`interface`,
`dictionary`, `enum`, `namespace`, `callback`, `mixin`, and the last name of
a `typedef`) is a type declaration. An operation's name is a function
declaration, a constant's name a readonly variable declaration, and a
member or argument name a variable. Built-in types are built-in types,
names after `:`, `includes` and `implements` are types, and other
capitalized names are types. `true`, `false`, `null`, `NaN` and `Infinity`
are built-in constants. `<`, `>`, `:` and the brackets are punctuation;
`=`, `?` and `...` are operators.

## Comparison with CodeMirror (117 of 229 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type → type+builtin | 53 | Built-in types carry the built-in modifier; CodeMirror's `variable-3` does not |
| type+builtin → meta | 18 | Extended attribute names are meta (CodeMirror: `builtin`) |
| gap → punctuation | 15 | Brackets, `,` and `;` |
| variable → type | 9 | The parent interface and both sides of `includes` and `implements` are types |
| variable+declaration → type+declaration | 8 | Declared interfaces and typedefs are types |
| gap → operator | 3 | `...` |
| operator → punctuation | 3 | `:` and the `<` `>` of `sequence<long>` |
| variable → variable+declaration+readonly | 2 | The `const` name |
| variable → function+declaration | 1 | An operation's name |

Web IDL also differs where the sample has no example: `namespace`, `mixin`,
`includes`, `async` and `constructor` are keywords, `undefined`, `bigint`,
`record` and `ObservableArray` are built-in types, and an extended attribute
list continues across lines.
