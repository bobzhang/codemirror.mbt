# mIRC

mIRC scripting as a `Mode[State]`, registered as `mirc` and `mrc`.

## State

`State` is `Code` or `Comment` for an open `/* ... */`. CodeMirror's mode
also carried whether a `$identifier(` parameter list was open; here `;`
starts a comment only at the start of a statement, which needs no state.

## Tags

| Construct | Tag |
| --- | --- |
| Commands (`echo`, `var`, `alias`, with or without `/`) and control words (`if`, `while`) at the start of a statement | keyword |
| `on` at the start of a statement | keyword |
| The name after `alias` | function+declaration |
| A command's `-switches` | attribute |
| `$identifiers` before `(` | function+builtin when mIRC defines them, function otherwise |
| Other `$identifiers` | variable+builtin when mIRC defines them, variable otherwise |
| `%variables` and `&binvars` | variable |
| `;` at the start of a statement, and the rest of its line | comment |
| `{`, `}`, `\|`, brackets and `,` | punctuation |
| Other words, a command's text | gap |

A statement starts at a line start, after `{`, `|` or `}`, and after the `)`
of a condition. Inside parentheses, control words such as `eq` and `and` and
the `is` comparisons (`ison`, `isin`, `iswm`) are keywords too.

## Comparison with CodeMirror (44 of 92 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| meta → comment | 14 | `;(( unparsed )) ;` is a comment; CodeMirror had a private `;((`…`));` block that mIRC does not define |
| gap → punctuation | 8 | Brackets are typed now |
| keyword → variable+builtin | 8 | `$nick` and `$me` are built-in values |
| keyword → function+builtin | 5 | `$calc(` calls a built-in identifier |
| string → variable | 4 | `%x` is a variable |
| gap → function+declaration | 4 | `alias test` defines `test` |
| number → gap | 2 | `\n` is text; mIRC has no escapes |
| keyword → gap | 1 | `"` is text |
| operator → attribute, gap → attribute | 2 | `-a` is a switch of `echo` |
