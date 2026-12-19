# APL

`mode()` is APL as a `Mode[Unit]`; `tokenizer` is the same mode erased.
`languages` knows it as `apl`.

## State

Strings and comments end with their line. CodeMirror carried whether the
next glyph is applied monadically or dyadically from line to line, but that
only chose between two of its private class names, both of which map to
`function`, so the state is empty.

## Within a line

- Primitive functions (`+ × ⍳ ⍴ ⌽ ⊖ ≢` and the rest) are built-in
  functions; primitive operators (`/ ⌿ \ ⍀ ¨ ⍣ ∘ . ⍨ ⍤ @`) and `← →` are
  operators. `∘.` is an operator, the outer product.
- A name is a variable, and a declared one when `←` assigns to it.
- `⍺ ⍵ ∇` and system names (`⎕IO`, `⍞`) are built-in variables; `⍬` is a
  built-in constant.
- `:If`, `:EndFor` and the other Dyalog control words are keywords.
- Numbers take `¯` for negation, exponents and `J` complex parts.
- `⍝` and `#` start comments; `'...'` (with `''` inside) and `"..."` are
  strings. Brackets, `;` and `⋄` are punctuation.

## Comparison with the CodeMirror mode (27 of 47 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| function → function+builtin | 8 | Primitives are built in |
| keyword → variable | 5 | CodeMirror styled every name as a keyword |
| (gap) → punctuation | 2 | Parentheses are typed |
| function → operator | 2 | `∘.` is the outer-product operator, not a function |
| (gap) → operator | 1 | `←`; CodeMirror's `apl-arrow` class maps to nothing |
| keyword → variable+declaration | 1 | `X←` assigns `X` |
| (gap) → variable+builtin+readonly | 1 | `⍬`; CodeMirror's `niladic` class maps to nothing |
