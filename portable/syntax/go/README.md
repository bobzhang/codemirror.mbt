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

## Not covered

- Names inside a `var (...)`, `const (...)` or `type (...)` group are not
  declarations, and struct fields are plain names.
- Composite literal types (`Point{1, 2}`) are plain names unless a type
  context above applies.
