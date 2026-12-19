# LaTeX (stex)

TeX and LaTeX as a `Mode[State]` with one line of lookahead, which TeX
itself never uses: it lets an embedded language read ahead as it would on
its own. The state is the block a line continues:
text, math opened by a delimiter (`$`, `$$`, `\(`, `\[`), a math
environment with its name, or a raw environment (`verbatim`, `comment`,
`minted`, `lstlisting`) with its name and, for code, the embedded
language's state. Argument styling is read on the command's own line, so
an unbalanced `{` does not change the state.

- Commands are `tag`; `\begin` and `\end` are `keyword`, and the
  environment name is a `type`.
- `\label{}` and `\bibitem{}` keys are `variable+declaration`; `\ref{}`,
  `\cite{}` and their kin `variable`; package, class and file names
  `string`; the options of `\usepackage` and `\documentclass` `attribute`.
- Control symbols (`\%`, `\{`, `\,`, `\\`) are `escape`.
- Math delimiters are `keyword`. In math, letters are `variable`, `^`,
  `_` and the arithmetic and relation signs `operator`, `&` and brackets
  `punctuation`. The argument of `\text{}`, `\mbox{}` and the like is text.
- `equation`, `align`, `gather`, `multline`, `eqnarray`, `displaymath`,
  `math` and their starred forms are math until their `\end{}`.
- The body of `verbatim` and its kin is a `string`, of `comment` a
  `comment`; the body starts right after `\begin{}`, so `[...]` there is
  body text. `minted{lang}` and `lstlisting[language=lang]` embed the
  language through `resolve`, and are strings while it has no native mode.
- A blank line ends math opened by a delimiter, as TeX would reject it.
- `mode(math=true)` starts and stays in math: `math_tokenizer` is what rst
  embeds for `:math:` and `.. math::`.

## Comparison with the CodeMirror mode (303 of 476 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → type | 48 | An environment name names a kind of block |
| tag → keyword | 30 | `\begin` and `\end` delimit blocks |
| variable+builtin+readonly → string | 14 | A package or class name is a file name |
| variable+builtin+readonly → variable | 14 | A `\ref` or `\cite` key refers to a label |
| gap → string | 12 | The body of `verbatim` is verbatim; CodeMirror read it as TeX |
| gap → operator | 10 | `+`, `-` and `=` in math are operators |
| gap → variable | 9 | `equation` is math, so its letters are variables |
| variable+builtin+readonly → variable+declaration | 9 | `\label` defines the key |
| tag → escape | 8 | Control symbols such as `\%` and `\,` are escapes |
| tag → string | 5 | `\text` inside `verbatim` is verbatim text |
| tag → operator | 5 | `^` and `_` are the superscript and subscript operators |
| variable+builtin+readonly → attribute | 4 | `[11pt]` is a class option |
| gap → punctuation | 2 | Parentheses in math |
| punctuation → string | 2 | Braces inside `verbatim` |
| gap → number | 1 | A digit in `equation` math |

The mode also differs where the sample has no example: numbers in text
are plain (CodeMirror styled them as atoms), `\verb|...|` is a string,
and a misplaced `}` is punctuation rather than an error.
