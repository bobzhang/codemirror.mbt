# Swift

`mode()` is Swift as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `swift`.

## State

Block comments nest and `"""` strings span lines, so the state between
lines is:

- `Code`;
- `Comment(depth, doc)`: inside block comments nested `depth` deep, and
  whether the outer one is a doc comment (`/** */`);
- `Text(hashes)`: inside a multi-line string, raw when `hashes` is above
  zero (`#"""`).

One-line strings end with their line. An interpolation `\(...)` is code
until its matching `)`; one that spans lines is not carried over, nor is a
block comment left open in it: the string resumes on the next line.

## Within a line

- `func name` declares a function; `class`, `struct`, `enum`, `protocol`,
  `extension`, `actor`, `typealias` and `associatedtype` declare a type,
  even when it reuses a built-in name (`enum Result`); `let` and `var`
  declare a variable. The module after `import` is meta.
- `name(` and `name {` (a trailing closure) are calls; `Name(` builds a
  type. The condition of `if`, `while`, `guard`, `for` and `switch` cannot
  take a trailing closure, so there `name {` is a name before the body. A name after `.` is a property or method, implicit members
  (`.pi`) included.
- `PascalCase` names are types, and `Int`, `String`, `Self` and the other
  standard types built in. `self` is `variable+builtin`. `ALL_CAPS` names
  are readonly. `$0` is a variable, and `` `name` `` a quoted name.
- `<...>` after a name is a type argument list when its contents can only
  be types; its brackets are punctuation.
- `@available` and other attributes, and `#if`, `#endif`, `#selector` and
  the other `#` directives, are meta.
- `///` and `/** */` are doc comments. Escapes are `escape`, and so are
  the `\(` and `)` around an interpolation. Raw strings (`#"..."#`) escape
  and interpolate only with their `#`s: `\#(x)`.

## Comparison with the CodeMirror mode (401 of 618 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → type | 62 | `PascalCase` names and type parameters are types |
| variable → type+builtin | 32 | `Double`, `Int`, `Error`: CodeMirror styled standard types `variable-2` |
| variable+declaration → type+declaration | 22 | The name after `struct`, `protocol`, `enum`, `class` |
| variable → function | 19 | `print(`, and enum cases with payloads (`case success(`) |
| comment → comment+doc | 13 | `///` |
| attribute → meta | 10 | `@available` is meta, as annotations are in the other modes |
| variable+declaration → meta | 10 | `import Foundation` names a module |
| type+builtin → meta | 9 | `#if` and `#endif` are directives |
| property → function | 8 | `Task.sleep(` and `.map {` are calls |
| variable+declaration → function+declaration | 7 | The name after `func` |
| string → escape | 5 | `\(`, `)` and `\n` |
| variable → variable+readonly | 5 | `DEBUG` is `ALL_CAPS` |
| operator → punctuation | 4 | Type argument brackets |
| property → punctuation | 4 | The `.` of a member is punctuation; CodeMirror styled `.pi` as one property |
| variable+builtin+readonly → variable+builtin | 4 | `self` is not readonly |
| variable+builtin+readonly → keyword | 3 | `nil` is a keyword |

## Not covered

- Argument labels (`Point(x: 0)`) and parameter names are plain variables.
- Custom operators are operator characters, one by one.
