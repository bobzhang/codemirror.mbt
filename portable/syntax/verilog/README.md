# Verilog and SystemVerilog

`verilog` is Verilog (IEEE 1364-2005) as a `Mode[State]`;
`mode(systemverilog=true)`, registered as `systemverilog` and `sv`, adds the
keywords and types of SystemVerilog (IEEE 1800-2017). The dialect lives in
the `Mode`, never in the state. The state between lines is the construct left
open: a `/* */` comment, a `(* *)` attribute, a `"` string whose line ended
with a backslash, or a SystemVerilog `"""` string.

Within a line, `` `define ``, `` `ifdef `` and every other directive or macro
use are meta, as are `$display` and the other `$` system tasks and `(* *)`
attributes. The macro named after `` `define `` is a meta declaration, the
one tested by `` `ifdef ``, `` `ifndef ``, `` `elsif `` and `` `undef `` is
meta, and `` `include <file> `` is a string. Sized and based numbers
(`8'hFF`, `4 'b1010`, `'sd3`), unbased unsized literals (`'0`, `'x`), reals
and time literals (`10ns`, `1step`) are numbers. `#` (delays and parameter
lists, `##` cycle delays) and `@` (event control) are operators; `'` before
`(` or `{` is a cast or assignment-pattern operator.

The name after `module`, `primitive` and `config` (SystemVerilog: `class`,
`interface`, `package`, `program`, `checker`, `covergroup`, `type`) is a type
declaration, and a `typedef` declares a type. The name after `function` and
`task` (SystemVerilog: `property`, `sequence`, `let`) is a function
declaration; a return type or `Class::` before it is a type. The name after a
built-in net or data type (`wire`, `reg`, `integer`; `logic`, `int`, ...), a
direction (`input`, `output`, `inout`, `ref`), `parameter`, `localparam` or
`genvar` is a variable declaration, as is each name after a comma in the same
list and the name after the `}` of a `struct` or `enum`. A name followed by
another name, `#` or `::` is a type, so `fifo #(8) u_fifo (...)` and `my_t x;`
declare `u_fifo` and `x`; the instance name after a gate primitive (`and g1
(...)`) is declared too. A name after `.` is a property, or a function when a
method call follows; `.port(sig)` connections in a list stay properties. A
name before `(` is a function. Escaped identifiers (`\bus+index `) are names.
`this` and `super` are built-in variables. `/** */` and `///` comments are
doc comments.

## Comparison with the CodeMirror mode

The golden sample is Verilog. CodeMirror has one keyword list for both
dialects; the SystemVerilog configuration is covered by the snapshot tests in
`verilog_test.mbt`.

### Verilog (110 of 202 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → meta | 63 | Directives and macro uses are meta; CodeMirror styled them `def` |
| keyword → type+builtin | 7 | `wire` and `reg` are built-in net and data types |
| meta → operator | 6 | `=`, `-`, `<=` and `+` are operators; CodeMirror styled every operator `meta` |
| gap → punctuation | 6 | `:`, `,` and `;` are typed |
| variable → type+declaration | 3 | The name after `module` declares a module |
| variable → variable+declaration | 3 | The parameter and port names being declared |
| variable+declaration → operator | 2 | `#` (parameter list) and `@` (event control) are operators, not declarations |
| variable → meta | 1 | The macro tested by `` `ifdef `` |
| variable → meta+declaration | 1 | The macro defined by `` `define `` |

## Not covered

- In Verilog mode the SystemVerilog words (`logic`, `class`, `int`) are
  ordinary names, as the 1364 standard has them.
- A declaration list is followed only within a line: in `wire a,` followed by
  `b;` on the next line, `b` is not marked as declared. Likewise the name
  after a `typedef struct { ... }` whose body spans lines (`} pair_t;`) is a
  plain variable.
- A label before `:` and the name after `end :` are plain variables.
- `` `define `` bodies are tokenized as code; their `\` line continuations
  are meta but carry no state, since the next line is code either way.
- `%d` format specifiers in strings are not escapes: they mean something only
  to `$display` and friends.
