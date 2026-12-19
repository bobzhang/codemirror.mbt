# Visual Basic .NET

`vb` is Visual Basic .NET as a `Mode[State]`. The state between lines is a
string left open: VB 14 string literals, plain and interpolated
(`$"...{x}..."`), may span lines.

Keywords are case-insensitive. The name after `Class`, `Module`,
`Structure`, `Interface`, `Enum` and `Delegate` is a type declaration, after
`Sub`, `Function`, `Operator` and `Event` a function declaration, after
`Property` a property declaration, after `Dim`, `Const`, `ReDim` and
`Static` (and each name after a comma in a `Dim`) a variable declaration,
and a name followed by `As` is a declared variable or parameter. The name
after `As`, `New`, `Of`, `Inherits`, `Implements` and `GetType` is a type.
A name before `(` is a call (VB indexes arrays with parentheses too, which a
lexer cannot tell apart) and a name after `.` is a property. `""` and, in
interpolated strings, `{{` and `}}` are escapes; an interpolation hole's
`{` and `}` are escapes around code. `&H1F`, `&O17`, `&B101`, type
suffixes (`10L`, `1.5F`, `2UI`) and `#1/1/2000#` date literals are numbers.
`#If`, `#Region` and the other directives, and `<Attribute>` lists at the
start of a statement, are meta. `And`, `AndAlso`, `Or`, `OrElse`, `Xor`,
`Not`, `Is`, `IsNot`, `Like` and `Mod` are operators; `Me`, `MyBase` and
`MyClass` are built-in variables.

## Comparison with the CodeMirror mode

### VB.NET (89 of 124 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → function | 9 | `.WriteLine(` is a call; CodeMirror styled `.WriteLine` as one variable, dot included |
| keyword → type+builtin | 7 | `Integer` is a built-in type, not a keyword |
| string → escape | 4 | `""` is an escaped quote |
| gap → punctuation | 4 | Parentheses are typed |
| variable → type+declaration | 4 | The name after `Module` |
| variable → function+declaration | 4 | The name after `Sub` |
| gap → operator | 1 | `=` is an operator |
| variable → punctuation | 1 | The `.` before a member is punctuation |
| variable → variable+declaration | 1 | The name after `Dim` |

## Not covered

- XML literals are not recognized.
- An interpolation hole is code only up to the end of its line.
