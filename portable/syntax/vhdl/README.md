# VHDL

`vhdl` is VHDL (IEEE 1076-2008) as a `Mode[State]`. The state between lines
is a `/* */` comment left open, and how many parentheses deep the line starts
inside an interface list: the parentheses after `port`, `generic` or a
subprogram's name, which usually span many lines. Inside an interface list
the names before an item's `:` are declarations (`clk, rst : in std_logic`);
the list closes with its `)`, and `begin`, `end` and `process` close it in
any case.

Keywords and names are case-insensitive. The name after `entity`,
`architecture`, `component`, `package`, `configuration`, `type` and
`subtype` is a type declaration, and the name after `function` and
`procedure` is a function declaration; after `end` they declare nothing
(`end entity foo`). The names before `:` after `signal`, `variable`, `file`,
`alias` and `attribute` are variable declarations, read-only after
`constant`, and the loop variable after `for` is declared. The name after `:`
in a declaration, after `of`, after `is` in a type declaration and after
`return` in a subprogram heading is a type, and so is a component named
before `port map`. Types of `std` and `ieee` (`std_logic`, `integer`,
`unsigned`) are built-in types, `rising_edge(`, `to_integer(` and the like
are built-in functions, and `true`, `false` and the severity levels are
built-in constants. A name after `.` is a property, and so is the attribute
after a tick. `and`, `or`, `not`, `xor`, `mod`, `rem`, `abs` and the shifts
are operators.

`'1'` is a character literal, but after a name or a closing bracket `'` is an
attribute tick (`clk'event`, `q'length`) or starts a qualified expression
(`std_logic_vector'("01")`). `X"FF"`, `B"1010"` and `8UX"0F"` are bit strings
and `16#FF#` is a based number: both are numbers. `"0101"` stays a string:
nothing in the literal says it is a bit vector rather than a `string`. A
time unit after a number (`10 ns`) is part of it. `""` in a string is an
escape, `\extended names\` are names, `--!` comments are doc comments, and a
VHDL-2019 tool directive (`` `if ``, `` `warning ``) is meta to the end of
its line.

## Comparison with the CodeMirror mode

### VHDL (112 of 162 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → property | 14 | A name after `.` is a field of a library or record |
| gap → punctuation | 13 | `;`, `.`, `(`, `)` and `:` are typed |
| variable → type+builtin | 12 | `std_logic` and `bit` are built-in types |
| variable → type+declaration | 6 | The names after `entity` and `architecture` are declared |
| variable → type | 3 | The entity after `architecture rtl of` is a type |
| variable → variable+declaration | 2 | The port names in the `port` list are declared |

## Not covered

- A name before `(` is a variable unless it is a built-in function: VHDL
  writes calls and array indexing alike (`f(x)`, `mem(addr)`).
- Formals in a `port map` or `generic map` (`a => x`) and enumeration
  literals in a type declaration are plain names.
- Record fields declared on their own lines are not marked as declarations.
- A tool directive is styled as a whole line; its condition is not
  tokenized.
