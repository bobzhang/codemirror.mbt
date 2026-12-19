# Textile

Textile as a `Mode[State]`. The state is the open block: its kind, and
whether it is extended (`bc..`), so it runs to the next block signature
instead of the next blank line.

- A block signature (`p`, `bq`, `bc`, `pre`, `notextile`, `fn1`, `div`,
  `table`, and its `.`) is `meta`; in a heading (`h1.`–`h6.`) the whole
  line is `heading`. Attributes such as `(class#id)` are `attribute`.
- `bq.` text is `quote`; `bc.`, `pre.` and `notextile.` text is `string`.
- The rows after a `table.` signature are table rows.
- List markers (`*`, `##`), table bars and definition-list marks are
  `punctuation`; table cell marks such as `_.` are `meta`. The text of a
  list item or a table cell is ordinary text.
- Phrase modifiers close on their own line: `*strong*` and `**bold**` are
  `strong`, `_em_`, `__italic__` and `??citation??` `emphasis`,
  `-deleted-` `deleted`, `+inserted+` `inserted`, `@code@` and
  `==notextile==` `string`. `^sup^`, `~sub~` and `%span%` have no tag of
  their own, so their text keeps the surrounding style.
- Links (`"text":url`), images (`!src!`), footnote references (`[1]`) and
  link definitions (`[name]url`) are `link`; `(c)`, `(r)` and `(tm)` are
  `escape`; inline HTML tags are `tag`.

## Comparison with the CodeMirror mode (148 of 322 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| type → gap | 41 | Nested list items and table cells are text; CodeMirror styled whole lines by nesting depth |
| variable → gap | 30 | List items and footnotes are text, as above |
| variable+builtin+readonly → string | 18 | Block code is code text, as in Markdown |
| string → link | 16 | An image is a link target, as Markdown images are |
| punctuation → quote | 12 | Block quote text is a quote |
| string → meta | 10 | The `notextile.` signature is a block marker, not the raw text |
| type → punctuation | 10 | List markers and table bars |
| type+builtin → gap | 10 | Superscript and subscript have no token type |
| type+builtin+readonly → string | 6 | `@code@` is code text |
| type → meta | 4 | Table heading marks `_.` |
| variable → meta | 4 | The `fn1.` signature |
| meta → link | 3 | A footnote reference links to its footnote |
| punctuation → meta | 3 | The `bq.` signature |
| variable+builtin+readonly → meta | 3 | The `bc.` signature |
| gap → meta | 2 | The `p` and `.` of a paragraph signature |
| variable → punctuation | 2 | Top-level list markers |

The mode also differs where the sample has no example: a phrase modifier
that does not close on its line stays plain text, and inline HTML is a
`tag` rather than a comment.
