# Sass

Sass's indented syntax as a `Mode[State]`. Each line is one statement,
told apart by how it starts: an at-rule, a mixin shorthand (`=name`,
`+name`), a variable (`$name:`), a property (`name: value` or
`:name value`), or a selector. The state is only an open comment: in the
indented syntax, `//` and `/*` comments run over the lines indented deeper
than them.

The tags follow the CSS mode: at-rules and `!important` are `keyword`;
class, id and placeholder selectors `meta`; element selectors `tag`;
pseudo-classes `type`; `&`, value keywords and hex colors constants
(`variable+builtin+readonly`); `$x:` a `variable+declaration`; numbers
with their unit `number`; `name(` a `function` (`@mixin` and `=` names
`function+declaration`); `#{}`, `:`, `,` and brackets `punctuation`.

## Comparison with the CodeMirror mode (176 of 275 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| operator → punctuation | 22 | `:`, `(` and `)` separate; they do not operate |
| variable+declaration → keyword | 12 | At-rules are keywords, as in the CSS mode |
| variable+builtin+readonly → function | 10 | `darken(` and `rgba(` are calls |
| variable → variable+declaration | 8 | `$primary:` defines the variable |
| number → variable+builtin+readonly | 7 | A hex color is a constant, as in the CSS mode |
| type → function | 6 | The mixin after `+` is called |
| gap → punctuation | 6 | Commas |
| meta → function+declaration | 6 | The mixin after `=` is defined |
| gap → number | 4 | A unit belongs to its number |
| tag → variable | 4 | `math` in `math.div` is a module |
| tag → variable+builtin+readonly | 4 | `blue` in a condition is a color keyword |
| tag → function | 3 | `div` in `math.div(` is a call |
| operator → number | 3 | `%` belongs to its number |
| meta → keyword | 1 | `=` is the shorthand for `@mixin` |
| type → keyword | 1 | `+` is the shorthand for `@include` |
| number → punctuation | 1 | The `.` of `math.div` |
| gap → variable+builtin+readonly | 1 | `&` is the parent selector |

The mode also differs where the sample has no example: attribute
selectors type their name and value, and `url()` takes a bare string.
