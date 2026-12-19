# LiveScript

LiveScript as a `Mode`: the CoffeeScript lexer of `syntax/coffeescript`
in its LiveScript dialect. On top of CoffeeScript it reads dashed names
(`is-array`), `/* */` block comments, `\word` and `<[ word list ]>`
strings, `"#name"` interpolation, radix numbers (`16rFF`), `//` heregexes,
the `!` call (`require! fs`), `it` and `that`, and LiveScript's keywords
and word operators (`to`, `til`, `xor`). Reserved words such as `package`
are `invalid`.

## Comparison with the CodeMirror mode (225 of 422 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → operator | 36 | `=`, `->`, `+` and `...` are operators (CodeMirror's `keyword operator`) |
| number+builtin+readonly → number | 24 | A number is a number (CodeMirror's `constant numeric`) |
| variable → function | 22 | `require!`, `map (...)`, `filter even`, `log` and `max` are called |
| variable → function+declaration | 19 | `add = (...) ->` and `name: ->` define functions |
| variable → property | 15 | Object keys and names after `.` (CodeMirror's `identifier`) |
| comment+doc → comment | 14 | A `/* */` comment is not documentation |
| gap → punctuation | 10 | Brackets |
| keyword → punctuation | 9 | `,` and `.` separate |
| keyword → property | 7 | `@name` is a property of `this`, and `length` after `?.` a property |
| string+doc → string | 6 | A heredoc is a string, not documentation |
| variable → punctuation | 6 | The `:` after an object key |
| string → property | 5 | `@name` inside `#{}` |
| gap → type+builtin | 5 | `Error` after `new` (CodeMirror's `language support class` maps to nothing) |
| function → type+builtin | 4 | `Math` is a built-in object |
| variable → type | 3 | `Bar` after `extends` |
| string → punctuation | 3 | `#{` and `}` |
| variable → type+declaration | 3 | `Foo` after `class` |
| variable → keyword | 2 | `if` at the start of a line |
| variable → operator | 2 | `to` builds a range |
| variable → variable+builtin | 2 | `it` is the implicit argument |
