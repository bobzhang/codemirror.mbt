# Stylus

Stylus as a `Mode[State]` with one line of lookahead. Stylus makes braces,
colons and semicolons optional, so `ul li` and `margin 0` look alike. A
line followed by a deeper-indented line heads a block, so it is a selector
or a mixin definition; the mode reads that next line through the
lookahead. Other lines are declarations (`name value`, `name: value`),
assignments (`$x = 1`, `a ?= b`), control flow (`if`, `else`, `return`),
at-rules, and mixin calls (`+mixin()`, `mixin()`). A line that ends in `{`
or `,` is a selector too. The state is only an open `/* */` comment,
whether it starts a line or follows code.

The tags follow the CSS mode, as in Sass: at-rules `keyword`, selectors
`meta`/`tag`/`type`, values constants, `$x =` `variable+declaration`,
calls `function`, a mixin definition `function+declaration`, `and`, `or`,
`not`, `is` and `defined` `operator`, a hash key or media feature before
`:` `property`.

## Comparison with the CodeMirror mode (366 of 546 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → keyword | 40 | At-rules are keywords, as in the CSS mode |
| gap → punctuation | 32 | Braces, colons and commas |
| keyword → function | 17 | `calc(`, `rgba(` and `+block-mix` are calls |
| variable → variable+declaration | 16 | `$color =`, `a =` and `@keyframes spin` define names |
| string → variable+builtin+readonly | 12 | An unquoted font name is a value keyword, not a string |
| variable → variable+builtin+readonly | 9 | A bare name in a value is a constant: without `$`, a Stylus variable cannot be told from a CSS keyword without a word list |
| meta → property | 8 | A vendor prefix is part of the property name |
| keyword → variable+builtin+readonly | 7 | Color names are value keywords |
| variable+builtin+readonly → function | 6 | `url(` is a call |
| attribute → variable+builtin+readonly | 6 | A media type is a value keyword |
| type+builtin → meta | 5 | An id selector is `meta`, as classes are |
| keyword → function+declaration | 5 | `mixin(args...)` over an indented block defines a mixin |
| variable+builtin+readonly → string | 4 | An attribute selector's value |
| variable+builtin+readonly → attribute | 4 | An attribute selector's name |
| keyword → operator | 3 | `and` in a media query |
| type → variable+builtin+readonly | 2 | `&` is the parent selector |
| variable+builtin+readonly → property | 2 | Hash keys |
| gap → type | 1 | The `:` of a pseudo-class |
| tag → variable+builtin+readonly | 1 | A name in an assigned value |

The mode also differs where the sample has no example: a selector without
a block under it on the next line (a blank line in between, or a comment)
is read as a declaration.
