# Go

`mode()` is Go as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `go` and `golang`.

## State

Only block comments and raw (backquoted) strings span lines, so the state
between lines is `Code`, `Comment` or `RawString`. Quoted strings and runes
end with their line.

## Within a line

- `func name` declares a function, and `func (r *T) name` a method: the
  receiver's name is a declared variable and its type a type. gofmt writes
  a space between `func` and a receiver, and none before the parameters of
  a function literal, which is how the two are told apart.
- `type Name` declares a type; `var` and `const` declare the names that
  follow them, and the name after a declared name is its type
  (`var count, total int`). The names before `:=` are declared
  (`x, err :=`).
- `name(` is a call, built in for `len`, `append`, `make` and the other
  built-in functions. A name after `.` is a field or method.
- A name is a type after another name (`x int`), after the `)` of a
  parameter list (a result type), after `[]`, `[n]` or `map[K]`, inside
  `map[...]`, and after a pointer `*` that follows a name or `]`. A
  pointer is written `*T` as gofmt prints it, with a space before it after
  a name (`p *T`); `a * b` and `a*b` multiply. In a qualified type
  (`http.Request`) the package is meta and the name a type.
- The package after `package` and an import alias are meta.
- `true`, `false` and `nil` are keywords, `iota` a built-in constant,
  `int`, `string`, `error` and the other predeclared types built-in types.
- Escapes in strings and runes are `escape`.

## Comparison with the CodeMirror mode (104 of 152 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 23 | Brackets, `,`, `;`, `:` and `.` are typed |
| variable → function | 7 | `fmt.Println(` is a call |
| variable → meta | 4 | `package main` |
| variable → function+declaration | 4 | `func main` |
| keyword → type+builtin | 3 | `int` is a type, not a keyword |
| string → escape | 2 | `\"` |
| gap → operator | 2 | `:=` is one operator; CodeMirror left its `:` unstyled |
| variable → variable+declaration | 2 | `x :=` and `y :=` declare |
| number → punctuation | 1 | The `.` of `fmt.Println`; CodeMirror took `.P` for a number |

## Indentation

The mode carries CodeMirror 5's Go indentation (`indent.mbt`), built on
CodeMirror's own context stack rather than `BracketRules`, whose
bracket matching and `case` handling differ from upstream's.

- Each `{`, `[` and `(` opens a context one unit past the line that opened
  it, or, when code follows the opener on its line, one column after the
  opener (`f(a,` lines the next argument up under `a`). A line starting
  with the context's closer goes back to that line, or to the opener's
  column.
- A closer pops the innermost context only, and only when it is of its own
  kind. Closing a context resets the rest of its line to the indentation
  of the line that opened it, so `foo(a,` / `b).bar(func() {` indents the
  function body from `foo`'s line.
- In a switch, `case` and `default` and their bodies all sit one unit past
  the `switch` line, except that a `case` or `default` right after a line
  that had one goes back to the `switch` line itself.
- Inside a block comment or a raw string the answer is `Pass`.
- Typing `{`, `}`, `)` or `:` re-indents the line.

The answers agree with CodeMirror 5 on every line of the golden sample
(`golden/__snapshot__/indent-compare-go.txt`). They also agree on harder
samples recorded from upstream (`indent_test.mbt`), down to upstream's
quirks: `p.case` marks a `case` too, since upstream reads `.` as a number,
and a `case` at the top level answers `-2`. A random differential over
800 generated samples found no other difference. Native differs only
here:

| Case | CodeMirror 5 | Native |
| --- | --- | --- |
| `}` right after `default:` or `case x:` (an empty or one-line case) | Stays at the case body's indentation, since a context marked by `case` ignores `}` | Closes the switch |
| `switch x { default: }` on one line | Never closes the switch, so every later line indents from its `{` | Closes it |
| A `"` string ending in `\` | Continues the string on the next line (`Pass`) | Ends the string with its line, as Go does |
| A comment glued to an operator, `i++// c {` | Reads `++//` as one operator and the comment as code | Reads the comment |

## Not covered

- Names inside a `var (...)`, `const (...)` or `type (...)` group are not
  declarations, and struct fields are plain names.
- Composite literal types (`Point{1, 2}`) are plain names unless a type
  context above applies.
