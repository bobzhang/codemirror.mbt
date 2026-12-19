# Diff

`mode()` is unified and git diffs as a `Mode[Bool]`; `tokenizer` is it
erased. The registry names it `diff` and `patch`.

Inside a hunk, a `+` line is inserted, a `-` line is deleted, a space starts
context and a `\` line (`\ No newline at end of file`) is a comment. A `@@`
hunk header is meta. Outside hunks, the `diff`, `---` and `+++` lines of a
file header are meta, and other header lines (`index`, `new file mode`) are
plain.

The state is whether the next line is inside a hunk. A `@@` line opens a
hunk; a line that cannot belong to one closes it. That is what tells a
deleted line that reads `-- comment` from a `---` file header.

## Comparison with CodeMirror (41 of 68 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → meta | 15 | The `diff --git` line starts a file header |
| deleted → meta | 6 | `--- a/x` names the old file; it deletes nothing |
| inserted → meta | 6 | `+++ b/x` names the new file |

Diff also differs where the sample has no example: trailing white space on
a changed line is part of the line. CodeMirror marked it as an error, which
the comparison does not count, since it skips spaces and tabs.
