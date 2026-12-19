# GNU assembler

`mode(architecture~)` is the GNU assembler as a `Mode[Bool]`, for `X86`
(the default) or `Arm`, as CodeMirror's `architecture` option chose.
`tokenizer` is the x86 mode erased. `languages` knows it as `gas`.

## State

Whether a `/* */` comment is open. Nothing else spans lines.

## Within a line

- At the start of a statement (a line, or after `;`): `name:` is a label
  (a declared variable), `name =` sets a symbol (declared), `.name` is a
  directive (meta) and any other name is the instruction mnemonic
  (keyword). CodeMirror knew no mnemonics.
- In operands, registers are built-in variables: `%eax` on x86, `r0`–`r15`,
  `sp`, `lr`, `pc` and the VFP registers on ARM. Other names are symbols,
  variables.
- Comments: `#` on x86, `@` on ARM (even right after a name, as in
  `r1@ copy`), and `/* */`, whose closer is looked for after the `/*`. ARM immediates `#10` and
  `#-4` are numbers. Numbers are decimal, `0x`, `0b`, `0f` floats and `'c`
  characters.
- Strings take `\` escapes. `$` and arithmetic are operators; brackets,
  `,`, `:` and `!` are punctuation.

## Comparison with the CodeMirror mode (34 of 150 units agree)

The sample's last six lines are ARM code compared under the default x86
architecture, which is why `@ comment` and `r0` are ordinary there. Every
difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| (gap) → variable | 30 | Operand symbols (`main`, `printf`) and the ARM lines' words under x86 |
| (gap) → keyword | 19 | Mnemonics: `movl`, `pushq`, `call`, `mov`, `ldr` |
| type+builtin → meta | 14 | Directives are meta; CodeMirror's `builtin` maps to a type |
| (gap) → meta | 13 | `.globl` and `.syntax`, which CodeMirror's directive list lacked |
| tag → variable+declaration | 9 | Labels define symbols |
| tag → variable | 5 | `=label` refers to a symbol; its `=` is an operator |
| type+builtin → variable | 5 | `.text` is the operand of `.section`, a section name |
| (gap) → punctuation | 3 | Commas |
| type → variable+builtin | 3 | `rbp`: every register is a built-in variable, whatever its width |
| variable → variable+builtin | 3 | `eax`, likewise |
| tag → operator | 2 | `=` |
| string → escape | 2 | `\"` |
| tag → punctuation | 2 | The `:` after a label |
| variable → keyword | 2 | `bx` begins a statement, so it is a mnemonic |
| (gap) → variable+builtin | 2 | The `%` of `%eax` belongs to the register |
| (gap) → operator | 1 | `$` marks an immediate |
| (gap) → variable+declaration | 1 | `x = 5` sets `x` |
