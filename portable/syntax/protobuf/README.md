# Protocol Buffers

`protobuf` is Protocol Buffers (proto2, proto3 and editions) as a
`Mode[State]`. The state between lines is a `/* */` comment left open
(`/** */` is a doc comment), or none.

The name after `message`, `enum`, `service`, `extend` and `group` is a type
declaration and the name after `rpc` a function declaration. A field,
`oneof` or enum value name (the name before `= N`) is a property
declaration. Option names, after `option` or inside a field's `[...]`, are
properties. Message types are types: capitalized names, a (dotted) name
followed by a field name, and the names in an `rpc`'s parentheses or a
`map<...>`. Scalar types (`int32`, `string`, ...) are built-in types.
Strings take C escapes.

## Comparison with the CodeMirror mode

### Protocol Buffers (96 of 162 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → type+builtin | 22 | Scalar types are built-in types, not keywords |
| gap → punctuation | 16 | Braces, brackets, parentheses and `;` are typed |
| variable → property+declaration | 8 | A field name is declared by its field |
| variable → type | 6 | The message types in an `rpc` signature |
| gap → operator | 6 | `=` is an operator |
| variable → type+declaration | 4 | The names after `message` and `service` |
| variable → function+declaration | 3 | The name after `rpc` |
| number → operator | 1 | The sign of `-0x1F` is an operator, as in the other modes |

`'x''y'` is two adjacent strings in Protocol Buffers, not one string with
an escaped quote; both modes style it as string.
