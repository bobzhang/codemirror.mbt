# Dylan

`mode()` is Dylan as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `dylan` and `dyl`.

## State

`Start` on the first line, where a header may begin; `Header` after a
`Keyword: value` line, until a blank line (an indented line continues the
value, but only after a header line, so indented code without a header is
code); `Code`; `Comment(depth~)` inside nested `/* */`
comments, which CodeMirror counted afresh on each line; and `Text(quote~)`
for a string whose line ends with `\`.

## Within a line

- Header keys are meta and their values strings.
- `define`, its adjectives (`sealed`, `open`, `abstract`) and its
  definition word are keywords, and the name after them is declared: a
  type after `class`, a function after `method`, `function`, `generic` and
  `macro`, a read-only variable after `constant`, a variable after
  `variable`, and meta after `library` and `module`. `end class <point>`
  and `end method distance` repeat the name as a reference.
- `let` declares a variable and `slot` a property; `constant slot` and
  the other slot adjectives are keywords. `use` names a library or
  module: meta.
- `<name>` is a type, `$name` a read-only variable and `*name*` a module
  variable. `name:` and `#"name"` are symbols, as are `#t` and `#f`,
  which CodeMirror's `atom` already mapped to built-in constants;
  `#key`, `#rest` and `#all-keys` are keywords.
- A name before `(` is a call, built in for `signal`, `error` and the
  other signaling functions; a name after `.` is a property. `with-` and
  `without-` macros are keywords.
- `::`, `;`, `.`, `,` and brackets are punctuation; `=>`, `:=`, `==`,
  `~=` and arithmetic are operators. Strings take `\` escapes and
  `\<hex>`; `#x1F`, `#b101` and `#o17` are numbers.

## Comparison with the CodeMirror mode (192 of 462 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → keyword | 84 | `define`, `class`, `method`, `library` and `constant` are keywords; CodeMirror styled them `def` |
| tag → type | 52 | `<integer>` and the other class names are types |
| variable → function | 30 | Calls (`sqrt(`, `format-out(`, `main(`) and the names repeated after `end method` and `end function` |
| variable → string | 18 | Header values |
| variable+builtin+readonly → meta | 14 | Header keys `Module:` and `Author:` |
| variable → meta | 12 | `use common-dylan`: a library |
| variable → function+declaration | 12 | `define method distance`, `define function main` |
| variable → punctuation | 11 | `;`; CodeMirror styled it `variable-2` |
| variable → meta+declaration | 11 | `define library hello-world` |
| tag → type+declaration | 7 | `define class <point>` |
| type+builtin → function+builtin | 6 | `signal(` calls a built-in function |
| variable → keyword | 3 | `use` |
| string → escape | 2 | `\n` |
| variable → property | 2 | `p.x` reads a slot |
| number → punctuation | 2 | The `.` of `p.x`; CodeMirror took `.x` for a number |
| variable → property+declaration | 2 | `slot x`, `slot y` |
| variable → variable+declaration | 2 | `let dx` |
