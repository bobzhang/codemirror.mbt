# Sieve

`sieve` is a `Mode[State]` for Sieve mail filters (RFC 5228). A script is
a list of commands: an identifier, its arguments and tests, then `;` or a
`{ ... }` block. The state is whether the line ends inside a `/* */`
comment, a quoted string or a `text:` string; all three span lines.

- `if`, `elsif`, `else`, `require`, `stop`, `return`, `break` and
  `foreverypart`, and the test combinators `not`, `allof` and `anyof`, are
  keywords. Every other identifier names an action or a test (`fileinto`,
  `reject`, `header`, `size`, ...) and is a function. `true` and `false`
  are constants. Identifiers are matched in any case.
- `:tags` (`:contains`, `:over`, `:comparator`) are attributes: they are
  tagged arguments, named options of the command or test.
- Numbers take an optional `K`, `M` or `G` quantifier.
- Quoted strings have `\"` and `\\` escapes. `text:` (in any case, like
  every Sieve identifier) opens a multi-line string, which only spaces and a `#` comment may follow on its line and
  which ends at a line holding only `.`. A leading `..` in it is an escaped
  `.`. In both kinds, `${name}` (RFC 5229 variables) is a variable.
- Brackets, `,` and `;` are punctuation. Any other character is invalid.

## Comparison with the CodeMirror mode (93 of 142 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → function | 24 | Actions and tests (`fileinto`, `reject`, `header`, `size`) are commands; CodeMirror styled only a few keywords |
| operator → attribute | 14 | `:contains` and `:over` are tagged arguments |
| gap → punctuation | 11 | Brackets, `,` and `;` are typed |
