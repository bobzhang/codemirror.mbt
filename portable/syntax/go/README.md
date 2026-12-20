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

Go indents by rules (`rules.mbt`, `@syntax.IndentRules`), laid out as gofmt
does: a line's indentation is worked out when it is asked for, from the
lines above it, and highlighting does no indentation work. The rules read
tokens, so brackets in strings, runes and comments never count.

- **Brackets:** a line after one that leaves `{`, `(` or `[` open goes one
  unit in from it; arguments are not aligned. A line starting with `}`, `)`
  or `]` goes back to the line holding its opener, and so does the line
  after one that closes brackets opened above it.
- **`switch` and `select`:** `case` and `default` labels go at their
  statement's level, and their bodies one unit in, also after a label
  split over lines or a one-line `case 1: work()`.
- **Labels:** `Outer:` goes one unit out from the statements around it.
- **Continued statements:** a line ending with a binary operator, or with
  a `.`, indents the statement's next line one unit. The block of a
  wrapped `if` or `for` goes one unit in from the statement, not from its
  last line.
- **Left alone (`Pass`):** a line inside a block comment or a raw string,
  except that a comment's line starting with `*` lines up under the
  comment's first line.
- **Electric input:** typing `}`, `)`, `]` or `default:` alone on a line,
  or a whole `case …:` label, re-indents the line.

Rules are a good guess, not a parse. CodeMirror 5's Go mode lays code out
differently, so the golden comparison
(`golden/__snapshot__/indent-rules-go.txt`, 23 of 30 answers agree) differs
on purpose:

| Case | CodeMirror 5 | Rules |
| --- | --- | --- |
| `case` and `default` | One unit inside the `switch`, with their bodies at the same column | At the `switch`'s level, with bodies one unit in, as gofmt does |
| An argument on the next line, `f(a,` / `b)` | Aligned after the `(` | One unit in from the line |
| A tab-indented line, with a unit narrower than a tab | Counts contexts, one unit each | Builds on the line as written, a tab wide |
| A closer of the wrong kind, `(1 +` / `}` | Closes the innermost context anyway | Goes back to its own kind's opener |
| A `case` at the top level | Answers `-2` | Answers 0 |
| `p.case` | Reads the `case` as a label | Reads it as a field |
| A label, `Outer:` | At the statements' level | One unit out, as gofmt does |
| Typing a label | Re-indents on `:` | Does not: struct keys typed the same way would jump |

`indent_test.mbt` records the rules' answers on harder samples first
recorded against CodeMirror 5, with a unit of one tab.

## Not covered

- Names inside a `var (...)`, `const (...)` or `type (...)` group are not
  declarations, and struct fields are plain names.
- Composite literal types (`Point{1, 2}`) are plain names unless a type
  context above applies.
