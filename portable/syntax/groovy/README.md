# Groovy

`mode()` is Groovy as a `Mode[State]`, with no lookahead. The state is the
stack of constructs open at the end of a line, innermost first, as a chain
`In(frame, rest)` ending in `Code`. A frame is a `/* */` comment (doc or
not), a string (`'`, `"`, `'''`, `"""`, slashy `/.../` or dollar-slashy
`$/.../$`), or a `${ }` interpolation with how many `{` are open inside it,
so a closure inside an interpolation may span lines and the string resumes
after its `}`. `'` and `"` strings end with their line (Groovy does not let
them span lines); the others continue. Most lines leave the state as
`Code`.

Within a line the mode colors the name after `def`, `var`, a type or a
generic type (`List<String> names`, `int[] counts`) as a declaration
(a function if `(` follows), the name after `class`, `interface`, `trait`,
`enum`, `record` and `@interface` as a type being declared, capitalized
names as types (default imports such as `String` and `List` as built in),
`name(` and `name {` as calls, the name after `.`, `?.`, `*.`, `.&`, `.@`
and `::` as a property, `key:` as a map key or named argument, `@Name` and
`@a.b.Name` as meta, and `package`/`import` paths as plain names. `/` and
`$/` start a slashy or dollar-slashy string where an operand is expected
(after an operator, `(`, `,`, a keyword or at the start of a line), and
divide after an operand. In GStrings, `${` and `}` and the `$` of
`$name.path` are escapes with the code or path colored inside; `\` escapes
are escapes, as are `$$` and `$/` in dollar-slashy strings and `\x` in
slashy strings, which are regexps.

### Groovy (98 of 166 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| property → function | 15 | `.toUpperCase()` and `list.each { }` are calls; a trailing closure is an argument |
| (gap) → punctuation | 14 | Brackets, `.` and `,` are typed now |
| string → regexp | 7 | A slashy string `/regex/` is a regex literal |
| variable → function+builtin | 7 | `println` is a method every object has |
| variable → type+builtin | 6 | `String` is a type, imported by default |
| string → escape | 4 | Interpolation delimiters `${`, `}` and `$` are escapes, by convention |
| variable → property | 4 | `prop` in `$obj.prop` is a property access |
| variable → variable+declaration | 4 | The name after `def` or a type is being declared |
| variable → type+declaration | 3 | The name after `class` is a type |
| (gap) → operator | 2 | `->` of a closure's parameters is an operator |
| variable → punctuation | 1 | The `.` in `$obj.prop` |
| variable → function+declaration | 1 | `def f(` declares a function |

Not covered:

- `/` at the start of a line starts a slashy string, as Groovy parses it; a
  division continued from the line before is read as a string.
- `def (a, b) = ...` and closure parameters are not declarations, as
  parameters are not in the MoonBit mode.
- An all-caps name is a type unless it follows a type and precedes `=`,
  `;`, `,` or `)` (`static final int MAX = 3`).
- Command chains (`foo bar baz`) are plain variables.
