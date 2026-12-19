# CSS, SCSS and Less

`mode(dialect~)` builds CSS (`Css`), SCSS (`Scss`) or Less (`Less`) as a
`Mode[State]`. Registered names: `css`, `scss`, `less`.

The state is a stack of open contexts: blocks, property values, at-rule
preludes, parentheses (in a selector or in a value), attribute selectors and
`#{}`/`@{}` interpolations. It also records a `/* */` comment left open, or
a string continued by a backslash.

Whether a name in a block is a property or starts a nested selector is
decided on its own line. A name followed by `:` is a property unless its
statement reaches `{` before any `;` or `}`, or the line ends with the `,`
of a selector list and no space follows the `:` (`a:hover,` against
`box-shadow: 0 1px #000,`). Comments are skipped in that scan. So `a:hover {` and `color:red;` both read right without
lookahead, and plain CSS nests the way CSS Nesting allows.

| Construct | Tag |
| --- | --- |
| Element selector, `*` | `tag` |
| `.class`, `#id`, `%placeholder`, vendor prefix `-webkit-` | `meta` |
| Pseudo-class or pseudo-element after `:` or `::` | `type` |
| Attribute selector name | `attribute` |
| Property name | `property` |
| `--custom`, `$var`, Less `@var` | `variable`, with `declaration` where defined |
| Value keyword, named color, `#hex` color, `&` | `variable+builtin+readonly` |
| `rgba(`, `@include name(`, Less `@detached()` | `function`; `@mixin name` and `@function name` add `declaration` |
| `@media`, `!important`, `and`, SCSS `in`/`if`, Less `when` | `keyword` |
| Keyframes name | `variable+declaration` |
| Numbers with units, strings, comments | `number`, `string`, `comment` |
| `{}();:,` and `#{` / `@{` | `punctuation` |
| Combinators and value operators (`>`, `+`, `~`, `/`, `*`, `==`) | `operator` |

## Comparison with CodeMirror

Every difference below is intended.

### CSS (3266 of 3684 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 319 | Braces, colons, semicolons, commas and parentheses are typed |
| variable+declaration → keyword | 43 | At-rules are keywords; CodeMirror styled them `def` |
| keyword → variable+builtin+readonly | 35 | Named colors are value keywords like any other; CodeMirror singled them out as `keyword` |
| variable → variable+declaration | 15 | The name after `@keyframes` is defined there |
| gap → operator | 6 | Selector combinators such as `>` |

### SCSS (277 of 459 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 74 | As in CSS |
| variable+declaration → keyword | 38 | At-rules (`@use`, `@mixin`, `@include`, `@each`, `@if`, `@else`, `@extend`) are keywords |
| tag → meta | 22 | A `%placeholder` is a selector like a class, not an element |
| variable → variable+declaration | 14 | `$var:` defines the variable |
| variable+builtin+readonly → property | 10 | Map keys before `:` (`(small: 12px)`) are keys, as media features are |
| function → function+declaration | 6 | The name after `@mixin` is defined there |
| invalid → number, invalid → punctuation | 6 | CodeMirror flagged the arguments of `math.div(16px, 2)` inside `#{}` as errors |
| tag → variable+builtin+readonly | 4 | `blue` in `@if $primary == blue` is a value, not an element |
| gap → meta | 2 | The `%` of a placeholder belongs to its name |
| tag → keyword | 2 | `in` of `@each` |
| gap → operator | 2 | `==` |
| gap → variable+builtin+readonly | 2 | `&` is the parent selector, styled as in Less |

### Less (248 of 367 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 55 | As in CSS |
| variable → variable+declaration | 23 | `@var:` defines the variable |
| variable+declaration → keyword | 13 | At-rules are keywords |
| invalid → variable+builtin+readonly | 9 | `@import (reference)` is an import option, not an error |
| variable → keyword | 7 | `@plugin` is an at-rule, not a variable |
| tag → keyword | 4 | `when` starts a mixin guard |
| variable+builtin+readonly → tag | 3 | `all` in `&:extend(.base all)` reads as a selector word |
| keyword → variable+builtin+readonly | 3 | Named colors, as in CSS |
| gap → operator | 2 | `*` in a value and the `~` of an escaped string |

Unknown property names are properties, not errors: CodeMirror flagged names
missing from its list, which goes stale as CSS grows.
