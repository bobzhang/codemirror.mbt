# Spreadsheet

Spreadsheet formulas (Excel, LibreOffice and the like) as a `Mode[State]`,
registered as `spreadsheet`. A formula lives on one line, so no token
survives a line end; CodeMirror's mode let a string or a bracketed
reference continue on the next line.

## Tags

| Construct | Tag |
| --- | --- |
| A name before `(` | function+builtin |
| Cell, column and row references (`A1`, `$C$3`, `B$4`) | variable, with their `$` |
| A sheet before `!`: `Sheet2!`, `'Sheet 1'!` | meta |
| The column of a structured reference `Table1[Column]` | property, with `\]` and `']` escapes |
| `"..."` strings, with `""` as an escape | string |
| `TRUE`, `FALSE` | keyword |
| Error values `#N/A`, `#REF!`, `#DIV/0!` | variable+builtin+readonly |
| A number run into letters, `12abc` | invalid |
| `+ - * / ^ & = <> <= >= % :` | operator |
| Brackets, braces, `,`, `;` and `!` | punctuation |

## Comparison with CodeMirror (31 of 65 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| string → meta | 8 | `'Sheet 1'` names a sheet; it is no string |
| variable+builtin+readonly → operator | 6 | `=`, `+` and `*` are operators; CodeMirror styled them as atoms |
| keyword → function+builtin | 5 | `SUM(` and `IF(` call built-in functions |
| string → escape | 2 | `\n` after a formula; CodeMirror's backslash words |
| gap → operator | 2 | `&` and `>` |
| operator → escape | 2 | `\]` in a structured reference |
| operator → property | 2 | The column name inside `[...]` |
| type+builtin → variable | 2 | The `$` of `$C$3` belongs to the reference |
| variable+builtin+readonly → punctuation | 2 | `,` between arguments |
| number → variable | 1 | The `3` of `$C$3` |
| gap → punctuation | 1 | The `!` after a sheet |
| variable+builtin+readonly → number | 1 | The `.` of `2.5`, which CodeMirror split off |
