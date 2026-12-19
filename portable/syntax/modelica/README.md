# Modelica

Modelica as a `Mode[State]`, registered as `modelica` and `mo`.

## State

`State` is `Code`, `BlockComment` for an open `/* ... */`, or `Str` for an
open string; Modelica strings may span lines.

## Tags

| Construct | Tag |
| --- | --- |
| The name after `model`, `class`, `record`, `block`, `connector`, `type`, `package`, `function`, `operator` | type+declaration |
| The name after `end` | type |
| `Real`, `Integer`, `Boolean`, `String` | type+builtin |
| A name followed by another name (`Voltage v`) | type |
| The name after a type: the component declared | variable+declaration |
| `sin`, `abs` and the other built-in functions before `(` | function+builtin |
| `der`, `connect` and the other reserved words | keyword |
| Other names before `(` | function |
| `'quoted identifiers'` | variable, or variable+declaration after a type |
| `;`, `,`, `.` and brackets | punctuation |

A component declaration keeps its type through `[3]` and dotted names, so
`Real[3] x` and `Modelica.SIunits.Voltage v` both declare their last name.
Only the first name of a list such as `Real x, y` is a declaration.

## Comparison with CodeMirror (68 of 102 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → variable+declaration | 11 | `x` in `Real x` and `'quoted id'` in `Integer 'quoted id'` are declared |
| variable+builtin+readonly → type+builtin | 11 | `Real` and `Integer` are built-in types; CodeMirror styled them as atoms |
| operator → punctuation | 6 | `;`, `(` and `)` are punctuation |
| variable → type | 3 | `Foo` in `end Foo` names the class |
| variable → type+declaration | 3 | `Foo` in `model Foo` declares a class |
