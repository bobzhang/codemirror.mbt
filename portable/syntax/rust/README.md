# Rust

`mode()` is Rust as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `rust` and `rs`.

## State

Block comments nest and ordinary strings span lines, so the state between
lines is:

- `Code`;
- `Comment(depth, doc)`: inside block comments nested `depth` deep, and
  whether the outer one is a doc comment (`/** */` or `/*! */`);
- `Text(hashes)`: inside a string, `-1` for an ordinary (or byte, or C)
  string with escapes, otherwise a raw string closed by `"` and that many
  `#`.

## Within a line

- `fn name` declares a function, `struct`, `enum`, `union`, `trait` and
  `type` a type, `let` and `let mut` a variable, and `const` and `static` a
  readonly variable. `mod name` is meta.
- `name(` is a call, `Name(` a tuple struct or variant (a type), and
  `name!` a macro call: the macro name and its `!` are a function, built in
  for the standard library's macros. `name::<T>(` is a call.
- A name after `.` is a field or method; `t.0` is a number.
- `path::` qualifiers are meta, or types when `PascalCase` (`HashMap::new`).
  `PascalCase` names are types; `i32`, `str`, `Self`, `Option`, `Result`,
  `Vec`, `String`, `Box`, `Some`, `None`, `Ok` and `Err` are built-in types,
  as in the MoonBit mode. `self` is `variable+builtin`. `ALL_CAPS` names are
  readonly.
- `<...>` after a name, `impl`, `fn` or `::` is a type argument list when
  its contents can only be types; its brackets are punctuation.
- `'a` is a lifetime, colored as a type; `'c'` and `b'x'` are characters.
- `#[...]` and `#![...]` are attributes: the opening, the attribute's name
  and the closing `]` are meta, its arguments code.
- `///`, `//!`, `/** */` and `/*! */` are doc comments. Escapes are
  `escape`.

## Comparison with the CodeMirror mode (266 of 706 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 120 | Brackets, `::`, `:`, `,`, `;` and `.` are typed |
| variable → type | 89 | `PascalCase` names and type parameters are types |
| variable → meta | 34 | `std::`, `collections::`: path qualifiers |
| variable+builtin+readonly → type+builtin | 31 | Primitive types and `Self` are types; CodeMirror used `atom` |
| variable → function | 26 | Calls and methods, and the turbofish call `null::<u8>(` |
| comment → comment+doc | 24 | `//!` and `///` doc comments |
| meta → type | 19 | Inside `#[derive(...)]` the derived traits are types |
| operator → punctuation | 16 | Type argument brackets |
| keyword → variable+builtin | 12 | `self` is a variable, as in MoonBit |
| variable+declaration → type+declaration | 10 | `struct Point`, `enum Shape` |
| variable+declaration → function+declaration | 10 | The name after `fn` |
| variable → type+builtin | 9 | `Result` and `Box` are built in |
| type → function+builtin | 8 | `println!` is a macro call; CodeMirror used `variable-3` |
| variable → comment, operator → comment | 9 | `/* /* nested */ */` nests; CodeMirror closed it at the first `*/` |
| keyword → type | 6 | `'static` is a lifetime, not the keyword |
| string → escape | 6 | `\"` and `\n` |
| meta → punctuation | 4 | The attribute's arguments are code |
| gap → operator | 3 | `&` |
| variable → property | 2 | `self.x` |
| gap → type | 1 | The `'` of `'static` |
| variable → keyword | 1 | `_` |

## Not covered

- Strings inside macro calls are not checked as format strings: `"{r}"` is
  a plain string.
- An attribute that spans lines is meta only on its first line.
- Struct fields and function parameters (`x: T`) are plain variables.
