# troff

troff, groff and man pages as a `Mode[Font]`. The state is the current
font: `\fB`, `\fI` and `\fR` change the font of the text after them, and
the font holds across lines until the next font escape.

- A request or macro (`.PP`, `.B`, `'br`) is a `keyword`. The arguments
  of the section macros `.TH`, `.SH` and `.SS` are a `heading`, and those
  of `.B` and `.I` are `strong` and `emphasis`.
- Escapes (`\fB`, `\(em`, `\*[name]`, `\s+2`, `\h'1i'`) are `escape`.
- Text in bold is `strong` and in italic `emphasis`.
- `\"` and `\#` start a comment anywhere on a line.

## Comparison with the CodeMirror mode (25 of 83 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| string → escape | 26 | Escapes are escapes, not strings |
| quote → heading | 10 | The arguments of `.TH` and `.SH` are section titles |
| gap → strong | 8 | Text after `.B` or `\fB` is bold |
| attribute → keyword | 8 | A request is a command, not an attribute |
| quote → keyword | 6 | `.TH` and `.SH` are requests like the others |

The mode also differs where the sample has no example: a `\"` comment
after text on a line is a comment; CodeMirror only knew `.\"` lines.
