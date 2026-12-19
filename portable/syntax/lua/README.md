# Lua

Lua 5.4 as a `Mode[State]`, registered as `lua`.

## State

`State` is `Code`, `LongString(level)` or `LongComment(level)` for an open
`[==[` string or `--[==[` comment with its number of `=` signs, or
`Quoted(mark)` for a quoted string whose line ended in `\` or `\z`. A
closer of another level, such as `]=]` inside `[[...]]`, is text, and its
last `]` may begin the real closer.

## Tags

| Construct | Tag |
| --- | --- |
| `function name`, `function a.b:name`, `local function name` | the last name is function+declaration |
| Names after `local` and `for`, until `=` or `in` | variable+declaration |
| `<const>` and `<close>` after `local` | attribute |
| A name before `(`, a string or `{` | function |
| A name after `:` | function |
| A name after `.` | property, or function when called |
| `print`, `pairs`, `require` and the other base functions | function+builtin |
| `math`, `string`, `table` and the other library tables, `self`, `_G`, `_ENV` | variable+builtin |
| `::label::` | meta |
| Escapes, including `\z` and `\u{...}` | escape |
| `...` and brackets, `,`, `;`, `.`, `:` | punctuation |
| `#!` on the first column of a line | meta |

## Comparison with CodeMirror (105 of 171 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 16 | Brackets, `,` and `...` are typed now |
| type+builtin → function | 11 | `floor` in `math.floor(...)`: CodeMirror styled `math.floor` as one built-in |
| type+builtin → variable+builtin | 10 | `math` and `string` are library tables |
| gap → operator | 7 | `=`, `..` and `+` are operators |
| variable → comment, gap → comment | 11 | `--[==[` closes only at `]==]`; CodeMirror ended the comment at the first line end |
| type+builtin → function+builtin | 5 | `print` is a built-in function |
| string → escape | 2 | `\"` |
| type+builtin → punctuation | 2 | The `.` in `math.floor` |
| variable → function+declaration | 1 | `local function f` declares `f` |
| variable → variable+declaration | 1 | `local s` declares `s` |
