# VBScript

`vbscript` is VBScript as a `Mode[Unit]`: no VBScript token survives a line
end (strings end at the line end), so every line starts in plain code.
`mode(asp=true)` adds the Classic ASP objects (`Response`, `Request`,
`Server`, `Session`, `Application`); configuration lives in the mode.

Keywords are case-insensitive, and `'` and `REM` start comments. The name
after `Class` is a type declaration, after `Sub` and `Function` a function
declaration (and the names in its parentheses parameter declarations), after
`Property Get`, `Let` and `Set` a property declaration, and after `Dim`,
`ReDim`, `Const`, `Private` and `Public` (and each name after a comma) a
variable declaration. Built-in functions such as `MsgBox` and `Len` are
built-in functions, `vb` constants are read-only built-ins, `WScript`, `Err`,
`Debug` and `RegExp` are built-in objects, a name before `(` is a call and a
name after `.` a property. `""` is an escaped quote. `&H1F` and `&O17` and
`#1/1/2000#` date literals are numbers. `And`, `Or`, `Not`, `Xor`, `Is`,
`Mod`, `Eqv` and `Imp` are operators.

## Comparison with the CodeMirror mode

### VBScript (118 of 173 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → property | 10 | A member after `.` is a property; CodeMirror styled `.Echo` as one variable, dot included |
| variable → variable+builtin | 10 | `WScript` and `Err` are built-in objects (CodeMirror's `variable-2`) |
| type+builtin → function+builtin | 9 | `MsgBox` and `Len` are built-in functions, not types |
| variable → variable+builtin+readonly | 8 | `vbOKOnly` is a built-in constant |
| string → escape | 4 | `""` is an escaped quote |
| variable → number | 3 | `&H1F` is one hexadecimal number; CodeMirror split it into `&` and a name |
| variable → variable+declaration | 3 | Names after `Dim` and a function's parameters |
| invalid → number | 2 | `10` of `10L` is a number; VBScript has no `L` suffix, so the `L` stays a name |
| gap → punctuation | 2 | Commas are typed |
| variable → punctuation | 2 | The `.` before a member is punctuation |
| operator → number | 1 | The `&` of `&H1F` |
| variable → function+declaration | 1 | The name after `Function` |
