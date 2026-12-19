# Dockerfile

`mode()` is Dockerfiles as a `Mode[State]`; `tokenizer` is it erased. The
registry names it `dockerfile` and `docker`.

An instruction keyword, matched case-insensitively, starts a line, and
`ONBUILD` takes another after it. The arguments are highlighted for what
every instruction shares: quoted strings with escapes, `$VAR` and `${VAR}`
references, `--flag` options with their `=`, the brackets and commas of the
JSON form, the names that `ARG` and `ENV` declare and the keys `LABEL`
sets, the stage name after `FROM ... AS`, and numbers that stand alone
(ports, counts). In the JSON form of `RUN`, `CMD`, `ENTRYPOINT` and
`SHELL`, which runs without a shell, `$VAR` is not expanded and stays part
of the string. Shell commands are not highlighted as shell.

A backslash at the end of a line continues the instruction. The state is
which kind of instruction the next line continues, if any. Comment lines
inside a continued instruction are comments, as Docker drops them.

## Comparison with CodeMirror (344 of 439 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → variable+declaration | 24 | `ARG` and `ENV` declare names; `AS` names a stage |
| gap → attribute | 23 | `--chown`, `--from` and other flags are attributes |
| gap → property | 17 | `LABEL` keys are properties |
| gap → punctuation | 9 | The brackets and commas of the JSON form |
| gap → operator | 8 | `=` after a declared name, a label key or a flag |
| string → variable | 8 | `$VERSION` in a double-quoted `LABEL` value is expanded |
| gap → keyword | 3 | The instruction after `ONBUILD` |
| gap → escape | 2 | The backslash that continues a line |
| gap → number | 1 | `exit 1`: a number that stands alone |

Dockerfile also differs where the sample has no example: `${VAR:-default}`
is one variable, `ENV NAME value` and `ARG NAME` (without `=`) declare
`NAME`, and an instruction keyword alone on its line is a keyword.
CodeMirror marked the rest of such a line as an error.
