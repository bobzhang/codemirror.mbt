# PowerShell

`mode()` is PowerShell as a `Mode[State]`. The state is what is open at the
end of a line: a `<# #>` comment, a `'...'` or `"..."` string (both may span
lines), an `@"`/`@'` here-string, the code inside a double-quoted string's
`$( )` (with how many parentheses are open in it and what is open inside
that in turn), or a command whose arguments continue after a line-ending
backtick. Brackets opened on a line otherwise do not outlive it.

Within a line the mode follows PowerShell's two parsing modes. The first
word of a statement or pipeline element is a command: `function+builtin`
for well-known cmdlets and their standard aliases (`Get-ChildItem`, `ls`,
`| % { }`, `| where { }`), `function` otherwise. After it, `-Name` is a
parameter (attribute), and bare words are plain argument text. Word
operators (`-gt`, `-and`, `-replace`) are operators. `[Type]` literals are
types (accelerators such as `[string]` and `[ordered]` are built in, the
namespace of `[System.IO.Path]` is a path), `[Name(...)]` is an attribute
(meta) whose bare arguments are properties, `Key =` is a hashtable key, and
a name after `.` or `::` is a property, or a method when `(` follows.
`function Name` and `class Name : Base` declare. Variables (`$x`, `${any
name}`, `$env:Path`, `@splat`) are variables, automatic ones (`$_`,
`$PSItem`, `$this`) built in, and `$true`, `$false` and `$null` keywords.
In double-quoted strings and here-strings, backtick escapes and doubled
quotes are escapes, variables are variables, and `$(`/`)` are escapes
around code. Keywords, operators, cmdlets and types are case-insensitive.

### PowerShell (301 of 501 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type+builtin → function+builtin | 56 | Built-in cmdlets are functions; CodeMirror's `builtin` class maps to a type |
| variable → property | 39 | Names after `.` and `::`, hashtable keys and named attribute arguments are properties |
| variable → meta | 22 | `[CmdletBinding()]` and `[Parameter(...)]` are attributes |
| variable → attribute | 17 | `-Format`, `-Path` and `-Recurse` are parameter names, styled as named arguments |
| variable → type+builtin | 15 | `[string]` and `[int]` are built-in types |
| variable → type | 13 | `[System.Exception]` and `[Math]` are type literals |
| variable → function+declaration | 12 | The name after `function` is being declared |
| variable → function | 5 | `Round` in `[Math]::Round(` is a method call |
| type+builtin → keyword | 5 | `$true` is a literal keyword |
| variable → (gap) | 4 | `Name` in `Select-Object Name` is bare argument text, not a variable |
| type+builtin → variable+builtin | 4 | `$_` is an automatic variable; CodeMirror's `builtin` class maps to a type |
| operator → attribute | 3 | The `-` belongs to the parameter name: `-Path` is one token |
| punctuation → escape | 3 | `$(` and `)` delimit a subexpression inside a string |
| operator → punctuation | 2 | `::` is static member access, punctuation like `.` |

### Not covered

- Bracket context does not cross lines: a bare word at the start of a line
  inside a multi-line hashtable is a key only when `=` follows it, and enum
  members on their own lines are taken for commands.
- `<# .SYNOPSIS #>` comment-based help is a plain comment, not a doc comment.
- Methods declared in a class body are colored as calls, not declarations.
- Bare words in expression mode (outside a command's arguments) are plain.
- `--%` (stop parsing) is not special.
