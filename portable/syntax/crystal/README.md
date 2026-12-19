# Crystal

`mode()` is Crystal as a `Mode[State]`, with no lookahead. The state is the
stack of constructs open at the end of a line, innermost first, as a chain
`In(frame, rest)` ending in `Code`. A frame is a quoted literal (kind, open
and close delimiter, nesting depth of a `%(...)` delimiter, whether it
interpolates), a `#{ }` interpolation or a `{{ }}` / `{% %}` macro (with how
many `{` are open inside it), or a heredoc body (its terminator and whether
it interpolates). So `"a #{ f("b #{ c` left open is three string and two
interpolation frames, and the next line resumes in the innermost one. A
heredoc's body starts on the line after its `<<-ID`, so the openers of a line
are pushed when the line ends, first opener on top; a body line whose
trimmed text is the identifier closes it. Most lines leave the state as
`Code`.

Within a line the mode colors the name after `def`, `fun` and `macro` as a
function being declared (operator names such as `+` and `[]=`, setters such
as `value=`, and `def self.name` included), the name after `class`,
`module`, `struct`, `lib`, `enum`, `union`, `annotation`, `alias` and `type`
as a type being declared, capitalized names as types (prelude types such as
`Int32` and `String` as built in), `name(` as a call, `.name` as a property,
`key:` as a named-tuple key or named argument, `?`/`!` method suffixes,
`@ivar`/`@@cvar`, symbols, char literals with escapes, and `@[...]`
annotations as meta. `/` and `%` start a regex or percent literal where an
operand is expected, or after a name and a space when no space follows
(`puts /x/`, `puts %w(a)`); otherwise they are operators. `%name` in a
macro is a fresh variable (meta). Escapes and `#{ }` are styled in `"..."`,
`%(...)`, `%Q`, `%r`, `/.../`, `:"..."` and `<<-ID` heredocs, not in `%q`,
`%w`, `%i` or `<<-'ID'`.

### Crystal (354 of 502 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| (gap) → punctuation | 27 | Brackets, `,`, `;` and `::` are typed now |
| variable+declaration → function+declaration | 22 | The name after `def`, `fun` and `macro` is a function, operator names included |
| tag → type+builtin | 21 | `Int32`, `String`, `UInt8` are prelude types; CodeMirror's `tag` maps to the `tag` type |
| variable → function+builtin | 12 | `puts` and the `property` macro are prelude methods |
| tag → meta | 9 | The annotation name in `@[JSON::Field(...)]` is part of the annotation |
| meta → escape | 9 | Interpolation delimiters `#{` and `}` are escapes, by convention |
| variable+builtin+readonly → string | 8 | Char literals `'c'` are strings; CodeMirror called them atoms |
| variable+declaration → type+declaration | 7 | The name after `module`, `class` and `lib` is a type |
| string → regexp | 6 | `%r{...}` is a regex literal |
| operator → punctuation | 6 | `.` and the type annotation `:` are punctuation |
| variable → number | 4 | `_i64` is the number's type suffix |
| tag → type | 3 | Capitalized names are types |
| variable+builtin+readonly → keyword | 3 | `nil` is a keyword, like `true` and `false` |
| variable+builtin+readonly → property | 3 | `key:` names a named-tuple field or argument, not a symbol value |
| operator → meta | 2 | The `::` inside an annotation name |
| variable → keyword | 2 | `in` is a keyword (`for x in`, `case ... in`) |
| variable+builtin+readonly → punctuation | 2 | `:` after a key, and the `}` CodeMirror swallowed into `'\n'` |
| variable → escape | 1 | The `n` of `'\n'`: CodeMirror ended the char literal at the backslash |
| variable+builtin+readonly → escape | 1 | The `\` of `'\n'`, as above |

Not covered:

- `{{ }}` and `{% %}` are macro code inside every interpolating string, as
  in CodeMirror. Crystal only expands them inside a macro body; elsewhere
  they are literal text, which the mode would need the macro nesting to know.
- An `@[...]` annotation is closed by its `]` on the same line only.
- `/` after a name and a space, with no space after it (`x /2`), starts a
  regex, as Crystal's own lexer would warn about.
- Block parameters `|a, b|` are plain variables between `|` operators, and
  parameters are not declarations, as in the MoonBit mode.
