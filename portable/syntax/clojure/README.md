# Clojure

`mode()` is Clojure (and ClojureScript and EDN) as a `Mode[State]`, with no
configuration. The state is what is open at the end of a line (a string, a
`#"..."` regular expression, or a form discarded with `#_`, with its bracket
depth and whether a string is open inside it) and whether a `fn` or `defn` form still waits for its parameter
vector, which usually comes a line or two after the name.

Within a line:

- The symbol after `(` is a call: special forms and the core macros that
  shape code (`defn`, `let`, `if`, `->>` and so on) are keywords, other
  `clojure.core` names `function+builtin`, and other names `function`.
  Elsewhere a `clojure.core` name is `variable+builtin`.
- The name after `def`, `defn`, `defmacro`, `defrecord` and the like is a
  declaration, and the symbols in the parameter vector of `fn`, `defn` and
  `defmacro` are `variable+declaration`.
- `ns/` before a name is a qualifier (`meta`); a capitalized name outside a
  call is a `type`.
- `:keywords` are `variable+readonly`; `nil`, `true`, `false` and `&` are
  keywords; `\c` is a character (`string`) and `#"re"` a `regexp`.
- Reader macros (`'`, `` ` ``, `~`, `~@`, `@`, `^`, `#`, `#'`, `#?`) are
  `meta`, and a form discarded with `#_` is a comment.

## Comparison with the CodeMirror mode

`../../golden/compare_functional_test.mbt` compares this mode with CodeMirror's
on the golden sample, as `../README.md` describes, and writes
`../../golden/__snapshot__/compare-clojure.txt`. Every difference below is
intended.

### Clojure (221 of 375 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → variable+readonly | 23 | A `:keyword` is a constant the program names, not a built-in |
| keyword → function+builtin | 21 | A core function in call position is a built-in function |
| keyword → variable+builtin | 19 | A core function outside call position is a built-in value; CodeMirror styled every core name a keyword |
| variable → variable+declaration | 18 | The name after `def`, and parameters in a `defn` vector |
| variable+builtin+readonly → keyword | 12 | `nil`, `true` and `false` are keywords, as in MoonBit |
| variable → function+declaration | 11 | The name after `defn` or `defmacro` is being defined |
| string → regexp | 10 | `#"..."` is a regular expression |
| type+builtin → function | 10 | `str/upper-case` is a call |
| keyword → variable+declaration | 8 | `name` and `test` are parameters here, not the core functions |
| type+builtin → comment | 7 | A form discarded with `#_` is a comment |
| variable → comment | 5 | The rest of the discarded form |
| type+builtin → meta | 4 | `str/` is a namespace qualifier |
| variable → keyword | 2 | `&` marks the rest parameters |
| punctuation → comment | 2 | The brackets of the discarded form |
| meta → regexp | 1 | The `#` of `#"..."` |
| meta → comment | 1 | The `#` of `#_` |

Clojure also differs where the sample has no example: a `(comment ...)`
form is code, not a comment, since its body is usually code to try at a
REPL.
