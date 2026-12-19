# Common Lisp

`mode()` is Common Lisp as a `Mode[State]`, with no configuration. The state
is `Code`, a string, or a `#| |#` comment with its nesting depth; Common Lisp
block comments nest, which CodeMirror's mode did not count.

Within a line:

- The symbol after `(` is a call: special operators and standard macros
  (the `def`, `with-`, `do` and `prog` families, `let`, `cond`, `loop` and
  so on) are keywords, standard functions `function+builtin`, and other
  names `function`. Elsewhere a standard function is `variable+builtin`.
- The name `defun`, `defmacro`, `defgeneric` and `defmethod` define is
  `function+declaration`; `defvar` and `defparameter` give
  `variable+declaration`, `defconstant` adds `readonly`, and `defclass`,
  `defstruct` and `deftype` give `type+declaration`. Parameters of `defun`
  and `lambda`, and the names `let`, `flet` and `labels` bind, are
  `variable+declaration`.
- `#'f` names a function; `#+feature` and `#-feature` are `meta`, as are
  `'`, `` ` ``, `,` and `,@`.
- `:keywords` and quoted symbols are `variable+readonly`; `nil`, `t` and
  lambda-list keywords such as `&rest` are keywords; `#\c` is a character
  (`string`); `#x1F`, `#b101` and `#36rZZ` are numbers, and `1+` is a
  symbol.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-commonlisp.txt`. Every difference below is
intended.

### Common Lisp (59 of 95 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → function+builtin | 10 | `*`, `format` and `car` are standard functions |
| variable → function+declaration | 6 | The name after `defun` is being defined |
| gap → variable | 5 | `|sym|` is a symbol; CodeMirror's `symbol` class maps to nothing |
| variable → keyword | 5 | `&rest` is a lambda-list keyword |
| variable+builtin+readonly → variable+readonly | 4 | A `:keyword` is a constant the program names, not a built-in |
| gap → meta | 2 | `#'` is a reader prefix |
| variable → variable+declaration | 2 | The parameter `x` and the name `let` binds |
| variable → number | 1 | `#x1F` is one hexadecimal number; CodeMirror stopped at `F` |
| variable+builtin+readonly → keyword | 1 | `t` is a keyword |
