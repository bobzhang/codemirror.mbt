# CoffeeScript

CoffeeScript as a `Mode[State]`, built by the lexer this package shares
with LiveScript (`mode(dialect=LiveScript)`). The state is the multi-line
token a line ends in: a `###` block comment, a string (strings may span
lines), a `'''` or `"""` heredoc, a `///` heregex, or embedded
JavaScript between backticks (and, in LiveScript, a `<[ ]>` word list). `#{}` interpolation
is read within a line.

- A name after `.` is a `property`; before `:` a `property`, or a
  `function+declaration` when a function (`->`, `=>`) follows; assigned a
  function, a `function+declaration`; called with `(` or with an argument
  after a space (`console.log x`), a `function`.
- `@name` is a `property` of `this`; `this` and `@` are
  `variable+builtin`; the name after `class` is a `type+declaration` and
  after `extends` or `new` a `type`.
- `true`, `yes`, `on`, `null` and the like are constants
  (`variable+builtin+readonly`); `and`, `or`, `not`, `is`, `isnt`, `in`
  and `instanceof` are `operator`.
- `/` starts a `regexp` where a value cannot end, so `a / b` divides and
  `x=/re/` matches.
- `=` and the other operators are `operator`; brackets, `,`, `:` and `.`
  `punctuation`.

## Comparison with the CodeMirror mode (137 of 185 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → function+declaration | 17 | `constructor:` and `method:` define functions |
| string → regexp | 7 | A regular expression is a regexp (CodeMirror's `string-2`) |
| punctuation → operator | 7 | `=` assigns: it is an operator |
| property → function | 4 | `call` in `obj.prop?.call()` is called |
| variable → type | 3 | `Bar` after `extends` is a class |
| string → punctuation | 3 | `#{` and `}` delimit interpolation |
| variable → type+declaration | 3 | `Foo` after `class` is declared |
| variable → property | 2 | Object keys |
| string → variable | 1 | The code inside `#{}` |
| variable → regexp | 1 | `g` is the regular expression's flag |
