# Z80 and eZ80

`mode(ez80~)` is Z80 assembly, or eZ80 with `ez80=true`, as a `Mode[Unit]`;
`tokenizer` and `ez80_tokenizer` are the two modes erased. `languages`
knows them as `z80` and `ez80`. eZ80 adds mnemonic suffixes (`ld.sil`) and
the `mb` register.

## State

None: every statement ends with its line.

## Within a line

- A name in the first column, or any name followed by `:`, is a label (a
  declared variable).
- The first word of a statement is its mnemonic (keyword), or a
  directive (`db`, `equ`, `org`, `.org`, `#define`): meta. The name after
  `#define` is declared.
- Operands: registers (`a`, `hl`, `ix`, `ixh`, `af'`) are built-in
  variables; a condition code (`nz`, `c`, `po`) right after `jp`, `jr`,
  `call` or `ret` is a keyword; `$` alone is the current address, a
  built-in variable. Other names are symbols, variables.
- Numbers: `$1F`, `%0101`, `0FFh`, `100h`, `17o`, `101b`, `0x1F` and
  character constants `'a'`. Strings are `"..."`. `;` starts a comment.

## Comparison with the CodeMirror mode

### Z80 (36 of 85 units agree)

CodeMirror styled only indented lines, and its register classes (`var2`,
`var3`) map to nothing. Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → meta | 11 | `.org` and `#define` are directives; CodeMirror's `def` read as a declaration |
| (gap) → punctuation | 10 | `:`, `,` and parentheses |
| (gap) → variable+declaration | 6 | The label `start` and the macro `X` being defined |
| (gap) → number | 5 | `100h`, and `1` after a register CodeMirror flagged as invalid |
| (gap) → keyword | 4 | The unindented line's `ld`, and the condition `nz` |
| (gap) → variable | 4 | The jump target `loop` |
| (gap) → variable+builtin | 4 | Registers |
| invalid → variable+builtin | 3 | `ixh` is an undocumented but widely supported register |
| (gap) → meta | 2 | `db` is a directive |

### eZ80 (19 of 36 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| (gap) → variable+builtin | 7 | Registers |
| (gap) → variable | 4 | The call target `func` |
| (gap) → punctuation | 4 | `,` and parentheses |
| (gap) → operator | 2 | `+` in `(ix+1)` |
