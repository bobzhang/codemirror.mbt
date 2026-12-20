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

## Indentation

The mode carries CodeMirror 5's Rust indentation (`indent.mbt`), which is
what upstream's simple mode gives every language that marks brackets:

- every `(`, `[` or `{` pushes the column one unit past the line it is on,
  and every `)`, `]` or `}` pops the latest column, whatever bracket
  opened it;
- a line goes to the latest column, one further down the stack for each
  closer that starts it, as long as the closers touch (`})` dedents twice,
  `} )` once);
- inside a block comment the answer is CodeMirror's `Pass`, and inside a
  string no closer dedents.

Only `}` alone on its line re-indents it as it is typed (upstream's
`electricInput`). `BracketRules` does not reproduce this: it pairs each
closer with an opener of its kind and puts a line of closers at the line
that opened them.

Brackets count where the mode tags them punctuation, plus an attribute's
own `#[` and `]`, which it tags meta: upstream counts `#[` when the
attribute does not close on its line.

The answers agree with CodeMirror 5 on every line of the golden sample
(`golden/__snapshot__/indent-compare-rust.txt`) and of a harder sample
recorded from upstream (`indent_test.mbt`). They differ only where
upstream's tokenizer goes wrong:

| Case | CodeMirror 5 | Native |
| --- | --- | --- |
| A nested block comment spanning lines, `/* a /* b */` | Ends the comment at the first `*/` and indents the next line as code | Passes, since the comment is still open |
| A comment right after an operator, `1 +// {` or `=/* ( */` | Reads `+//` and `=/*` as one operator, so the comment's brackets count | Skips the comment |
| Code after an attribute on its line, `#[inline] fn f(a: [u8; 2],` | Takes the line up to its last `]` as the attribute, so the `(` does not count | Counts the `(` |
| A raw string with fewer `#` inside, `r##"a "# b"##` | Ends the string at `"#` and opens a new one at `"##`, which runs on | Ends the string at `"##` |

## Not covered

- Strings inside macro calls are not checked as format strings: `"{r}"` is
  a plain string.
- An attribute that spans lines is meta only on its first line.
- Struct fields and function parameters (`x: T`) are plain variables.
