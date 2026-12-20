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

## Indentation

CSS, SCSS and Less indent by rules (`rules.mbt`, `@syntax.IndentRules`),
close to VS Code's: a line's indentation is worked out when it is asked
for, from the lines above it, and highlighting does no indentation work.
The rules read tokens, so brackets in strings and comments never
count.

- **Brackets:** a line after one that leaves `{`, `(` or `[` open goes one
  unit in from it. A line starting with `}`, `)` or `]` goes back to the
  line holding the outermost one's opener, and so does the line after one
  that closes brackets opened above it.
- **Values and preludes:** a line starting inside a property's value or an
  at-rule's prelude (the lexical state says so) goes one unit in from
  where the declaration or at-rule started; a `{` starting such a line
  stays at the at-rule's level, and so do the block the prelude opens and
  its `}`.
- **Left alone (`Pass`):** a line inside a block comment, or a string
  continued with `\`.
- **Electric input:** typing `{`, `}`, `)` or `]` alone on a line re-indents
  it, so a `{` on its own line after an at-rule goes back to its level.

Rules are a good guess, not a parse. On the golden samples they agree with
CodeMirror 5 on 320 of 322 CSS answers, 34 of 36 SCSS ones and every Less
one (`golden/__snapshot__/indent-rules-{css,scss,less}.txt`); the others are
lines inside block comments, which CodeMirror 5 indents as code.

On harder samples recorded from upstream (`indent_test.mbt`), the rules
differ where the sample is indented oddly: they build on the lines above as
written, where upstream counts contexts. Elsewhere:

| Case | CodeMirror 5 | Rules |
| --- | --- | --- |
| A block after a prelude or parameters continued over lines, `@media a and` / `  (b) {`, `@mixin foo($a,` / `$b) {` | Indents the block from the last line's column | Indents it from where the at-rule started |
| An attribute selector's `[` left open | Not tracked | Indents the next line |
| `)` closing `@include mix(` over several lines | Keeps the argument indent, since it opens no context for the parentheses of an at-rule | Dedents to the `@include` |
| SCSS after an interpolated property name, `#{$p}-left: 1px;` | Loses the enclosing block, so every later line drops to column 0 | Keeps the block |
| SCSS value continued after a property CodeMirror does not know | Gives the block's indent, since a value context opens only after a known property | Indents the value one unit, as for known properties |
| `}` of a Less detached ruleset, `@r: { … }` | Does not dedent | Dedents |
| Typing `{`, `)` or `]` alone on a line | Does not re-indent | Re-indents |
| Typing `}` after other text | Re-indents | Does not; the line's indentation does not depend on it |
