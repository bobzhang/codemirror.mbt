# Fortran

`fortran` is free-form Fortran as a `Mode[State]`. The state between lines
holds a string continued with `&` (its quote) and whether the line ended
with `&` inside a type declaration's list of names, so that the names on the
next line are declared too.

Keywords are case-insensitive. The name after `program`, `module`,
`submodule`, `block` and `interface` is a declaration, after `subroutine`,
`function` and `procedure` a function declaration, and after `type` (or
`type, extends(...) ::`) a type declaration; after `end` the same names are
references. A type declaration statement (`real(8) :: x = 1.5d0`,
`integer i, j`) declares its names, and `type(point)` names a type.
Intrinsic procedures are built-in functions, the name after `call` is a
function, a name after `%` is a component (property), a name before `=` in
parentheses is a keyword argument, `.eq.` and the other dotted operators are
operators, and `.true.` and `.false.` are keywords. Strings use `''` and
`""` as escapes. `B'0101'`, `O'17'` and `Z'FF'` are numbers, as are kind
suffixes such as `1.0e-3_dp`. Lines starting with `#` are preprocessor
directives (meta).

## Comparison with the CodeMirror mode

### Fortran (107 of 130 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 8 | Parentheses and commas are typed |
| variable → variable+declaration | 7 | The program name and the names a type declaration declares |
| operator → punctuation | 4 | `::` separates a declaration's attributes from its names; it is not an operator |
| type+builtin → function+builtin | 4 | `sqrt` is an intrinsic function; CodeMirror styled intrinsics like types |

## Not covered

- Fixed-form (Fortran 77) source: `C` in column 1 and column-6
  continuation are not recognized.
- A name before `(` stays a variable unless it is intrinsic or follows
  `call`, since array references use parentheses too.
