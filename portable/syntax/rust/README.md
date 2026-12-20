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

Rust indents by rules (`rules.mbt`, `@syntax.IndentRules`), in rustfmt's
layout: a line's indentation is worked out when it is asked for, from the
lines above it, and highlighting does no indentation work. The rules read
tokens, so brackets in strings, comments and character literals never
count.

- **Brackets:** a line after one that leaves `(`, `[` or `{` open goes one
  unit in from it, so arguments are indented one level, not aligned. A
  line starting with `)`, `]` or `}` goes back to the line holding the
  outermost one's opener, and so does the line after one that closes
  brackets opened above it. An attribute's `#[`, which the mode tags meta
  (and its `]` on the same line), counts as a bracket.
- **Continued statements:** a line ending with a binary operator, `=`, a
  closure's `|x|` or a match arm's `=>` carries its statement on: the next
  line goes one unit in from where the statement started, and so do the
  statement's later lines. So does a line starting with `.` (a method
  chain) or with a binary operator and a space (`&& b`, `+ c`). A
  pattern's leading `|`, a struct update's `..`, a `>` (which may close
  type parameters), prefix operators (`&x`, `*x`, `-1`) and a closure `||`
  passed as an argument (`|| {`, or a line ending with `,`) do not; nor
  does a macro repetition's `)*` or `)+` at a line's end.
- **`where` clauses:** after `where` alone on its line, the bounds go one
  unit in; a line starting with a bound (`T: Clone`, `I::Item: Debug`,
  `Vec<T>: Send`, `for<'a> &'a T: Trait`, `'a: 'b`) carries the clause on,
  so the `{` or `;` after the clause goes back to its level. A field named
  by a primitive type (`str: &str`) or a loop label (`'outer: loop`) is not
  a bound. A `{` on its own line after a condition continued
  over lines goes back to the `if` the same way.
- **Left alone (`Pass`):** a line inside a block comment, or a string that
  spans lines; a block comment's line starting with `*` lines up one
  column in from the line the comment started on.
- **Electric input:** typing `{`, `}`, `)` or `]` alone on a line
  re-indents it, and so does typing `.` at the start of a line (a method
  chain), then `..` (a struct update, which takes back what the `.` added).

Rules are a good guess, not a parse. On the golden sample they agree with
CodeMirror 5 on 24 of 50 answers
(`golden/__snapshot__/indent-rules-rust.txt`): the sample is indented by 4
columns, the comparison uses an indent unit of 2, and the rules build on
the lines above as written, where upstream counts a stack of bracket
columns. Every one of the 26 other answers is that difference.

On a harder sample recorded from upstream (`indent_test.mbt`), the rules
also differ where the sample is indented oddly (a tab-indented function, an
argument aligned by hand). Elsewhere:

| Case | CodeMirror 5 | Rules |
| --- | --- | --- |
| A `where` clause's bounds | At the `where`'s level | One unit in, as rustfmt does |
| A method chain's `.iter()` lines | At the statement's level | One unit in |
| A line ending with an operator, `let a = 1 +` | Not continued (upstream counts brackets only) | The next line goes one unit in |
| `}` closing a block opened after other brackets, `call(x, {` / `  y` / `}` | Pops the stack's latest column, one unit in from `call` | Goes back to `call`'s line |
| `} )`, closers apart | Dedents once, for `}` | Goes back to the line that opened `(` |
| A line inside a string that spans lines | The stack's column | Kept (`Pass`) |
| A block comment's line starting with `*` | Kept (`Pass`) | One column in from the comment's first line |
| A nested block comment spanning lines, `/* a /* b */` | Ends the comment at the first `*/` and indents the next line as code | Kept, since the comment is still open |
| A comment right after an operator, `=/* ( */` | Reads `=/*` as one operator, so the comment's brackets count | Skips the comment |
| Code after an attribute on its line, `#[inline] fn f(a: [u8; 2],` | Takes the line up to its last `]` as the attribute, so the `(` does not count | Counts the `(` |
| A raw string with fewer `#` inside, `r##"a "# b"##` | Ends the string at `"#` and opens a new one at `"##`, which runs on | Ends the string at `"##` |
| Typing `{`, `)`, `]`, `.` or `..` alone on a line | Does not re-indent (only `}` does) | Re-indents |

Not covered:

- Enter after a bound goes back to the `where`'s level, ready for the `{`;
  a further bound on the next line has to be indented by hand. (Re-indenting
  a whole clause places every line.)
- A bound wrapped onto a `+ Other` line goes one unit in from the `where`,
  not from the bound.
- Type parameters split over lines (`impl<` / `T,` / `> Foo`) are not
  indented, since `<` and `>` are not brackets.
- A bound on a primitive type (`u8: From<T>`) is not read as one, and a
  field with a capitalized name (`Foo: u32`, in FFI bindings) is.
- A binary `|`, `>` or `>>` starting a line (`| Flags::WRITE`) does not
  carry the statement on; `|` there is read as a pattern's.
- Continuations do not nest: in `let v =` / `values.iter()` / `.map(f)`,
  the `.map` line goes one unit in from `let`, like `values.iter()`.
- A condition continued over lines with its `{` on the last one
  (`if a` / `    && b {`) indents its block from that line, one unit too
  far; rustfmt puts that `{` on a line of its own, which works.
- In the editor, a whitespace-only line inside a string loses its
  whitespace on re-indent: the editor clears blank lines before it reads a
  `Pass`.

## Not covered

- Strings inside macro calls are not checked as format strings: `"{r}"` is
  a plain string.
- An attribute that spans lines is meta only on its first line.
- Struct fields and function parameters (`x: T`) are plain variables.
