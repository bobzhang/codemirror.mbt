# COBOL

`mode()` is COBOL in fixed reference format as a `Mode[Unit]`; `tokenizer`
is the same mode erased. `languages` knows it as `cobol`, `cbl` and `cob`.

## State

None. CodeMirror carried an unterminated literal to the next line; in fixed
format a continued literal opens again on the next line with a quote after
the `-` indicator, so the literal ends with its line and the continuation
reads as a new literal.

## Within a line

Columns count tabs to stops of 8.

- Columns 1–6, the sequence number area, and 73–80, the identification
  area, are comments (when not blank).
- Column 7 is the indicator: `*` or `/` makes the line a comment, `-` a
  continuation (punctuation) and `D` a debugging line (meta).
- In the program text, reserved words are keywords and figurative
  constants (`ZERO`, `SPACES`, `HIGH-VALUES`) built-in constants. The
  picture string after `PIC` or `PICTURE [IS]` is a type. The name after a
  level number (`01 WS-X`) is a declared variable, and the name after
  `PROGRAM-ID.` and a paragraph or section header in area A are declared
  functions. Other names are variables.
- Literals take doubled quotes as escapes and `X"…"`, `N"…"` prefixes.
  `*>` starts an inline comment. `.` and `,` are punctuation; `+ - * / **
  = < >` are operators.

## Comparison with the CodeMirror mode (99 of 145 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+declaration → comment | 18 | The sequence number area is ignored by the compiler; CodeMirror's `def` read as a declaration |
| (gap) → variable | 12 | Data names, and `AAAAAAAA`, which the sample places at column 65, inside the program text |
| link → punctuation | 7 | The period ends a sentence; CodeMirror styled it `link` |
| (gap) → function+declaration | 5 | `PROGRAM-ID. HELLO` names the program |
| number → variable | 4 | COBOL has no `0x` literal (hexadecimal is `X"1F"`), so `0x1F` is a name |
