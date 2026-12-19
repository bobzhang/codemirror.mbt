# Haxe and HXML

`mode()` is Haxe as a `Mode[State]`. The state is what is open at the end of
a line: a `/* */` comment, a string (Haxe strings of both quotes may span
lines), or the code inside a single-quoted string's `${ }`, with how many
braces are open in it and what is open inside that in turn. Brackets opened
on a line otherwise do not outlive it.

Within a line the mode colors declarations (the name after `var`, `final`,
`function`, `class`, `interface`, `enum`, `abstract`, `typedef`, and
function, `catch` and `for` parameters), calls (a name before `(`), fields
(a name after `.`), object-literal and structure-type keys (`name:` after
`{` or `,` inside braces), type parameters (`Array<Int>`, with `<` and `>`
as punctuation), property accessors (`var x(get, never)`), `from`/`to` in
`abstract` headers, `#if`/`#elseif` with their condition and `#end` as meta,
`@:meta` as meta, `~/re/flags` as a regexp, and `$name`, `$$` and `${ }`
inside single-quoted strings (the `$`, `$$`, `${` and `}` as escapes, the
code inside as code).

`hxml_mode()` is the compiler's build-file format as a `Mode[Unit]`: every
line stands alone. Options (`-cp`, `--next`) are attributes, the name after
`-D` is a declaration, quoted arguments are strings, and the argument of
`--macro`, `-main`/`--main`/`-m` and `--run`/`-x` is tokenized by the Haxe
mode.

### Haxe (287 of 547 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 94 | Brackets, `:`, `,`, `.` and `;` are typed now |
| type → type+builtin | 53 | `Int`, `Float`, `Void`, `Dynamic`, `Array`, `String`, `StringTools` and the other top-level standard types are built in |
| attribute → keyword | 30 | `static`, `inline`, `public` and `private` are keywords |
| gap → operator | 18 | `=`, `+`, `...`, `&&` and the other operators are typed now |
| keyword → function+builtin | 10 | `trace` is a function (`haxe.Log.trace`), not a keyword |
| string → regexp | 9 | `~/ab+c/gi` is a regular expression literal |
| variable → function | 9 | A name before `(` is a call |
| variable+declaration → function+declaration | 9 | The name after `function` is a function |
| variable+builtin+readonly → keyword | 8 | `null` and `true` are keywords |
| variable → keyword | 7 | `package` is a keyword; CodeMirror's list lacked it |
| type → type+declaration | 5 | The name after `class` and `typedef` is being declared |
| property → variable | 3 | `bar` in `package foo.bar` is a package path segment, not a field |
| type → punctuation | 2 | The `<` and `>` of `Array<Int>`; CodeMirror styled `Array<Int>` as one type |
| number → operator | 1 | The `-` of `-1.5e3` is unary minus; the literal is `1.5e3` |
| type → variable+declaration | 1 | `X` in `static inline var X` is a variable being declared |
| variable → variable+declaration | 1 | `z` in `function inner(q:String, ?z)` is a parameter |

### HXML (43 of 91 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → attribute | 15 | `--next`, `-D` and `--macro` are options like any other |
| variable → attribute | 15 | `-cp`, `-main`, `-js` and `-lib` are options, styled as named arguments |
| gap → function | 7 | The `--macro` argument is Haxe code: `include(` is a call |
| gap → variable+declaration | 5 | The name after `-D` defines a compilation flag |
| gap → type | 4 | The `-main` argument is a class path; `Main` is a type |
| gap → punctuation | 2 | The parentheses of the `--macro` call |

### Not covered

- Bracket context does not cross lines: in a parameter list or object
  literal split over lines, a continuation line's `name:` is taken for an
  object key, so a parameter there is a property rather than a declaration.
- `<` right after a capitalized name opens type parameters, so `X<y` with a
  capitalized constant `X` is read as a type application.
- Macro reification (`$v{...}`, `$i{...}`, `macro : Type`) gets no special
  coloring; `$name` in code is a variable.
- HXML lines are independent, so an unterminated quote ends at the end of
  its line (the Haxe compiler reads HXML line by line too); CodeMirror
  carried it onward.
