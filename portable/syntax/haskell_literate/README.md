# Literate Haskell

`mode()` is literate Haskell as a `Mode[State]`. A line is code when it
starts with a `>` bird track or lies between `\begin{code}` and
`\end{code}`; every other line is prose, styled as a comment. The state is
whether a `\begin{code}` block is open, plus the embedded Haskell mode's
`TokenizerState`, which carries over prose lines: a comment opened on one
code line continues on the next.

The bird track is `meta`, and the Haskell mode runs on the rest of the line
with `TokenSink::embed`. The track stands for a space, so `> f x = ...`
gives Haskell `f x = ...` at column 0 and `f` is a declaration.
`\begin{code}` and `\end{code}` lines are `meta`.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-haskell-literate.txt`. Every difference below is
intended.

### Literate Haskell (27 of 40 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type+builtin → function+builtin | 5 | Prelude functions are functions, as in the Haskell mode |
| variable → variable+declaration | 5 | A name at the start of a code line is being defined |
| keyword → operator | 2 | `=` is an operator, as in the Haskell mode |
| type+builtin → operator | 1 | `+` is an operator, as in the Haskell mode |

CodeMirror's mode knows only bird tracks; `\begin{code}` blocks are new.
