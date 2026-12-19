# ASCII armor

OpenPGP ASCII armor (RFC 4880) as a `Mode[State]`. The state is where a
line falls in an armored block (outside, headers, data) and the block's
label, so `-----END` must name the label `-----BEGIN` opened.

- Boundary lines are `meta`, like Markdown's fence lines.
- Header names are `property`, their `:` `punctuation`, values `string`.
- Base64 data is a gap; a character base64 does not use is `invalid`, and
  so is text outside a block or an `END` line with the wrong label.

## Comparison with the CodeMirror mode (30 of 94 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → meta | 48 | A boundary line delimits a block, like a fence; it is not markup |
| variable+builtin+readonly → property | 14 | A header name is a field name, as in mbox and HTTP |
| variable+builtin+readonly → punctuation | 2 | The `:` after a header name |

The mode also differs where the sample has no example:

- A `BEGIN` line after a closed block opens another block, so a signed
  message followed by its signature highlights; CodeMirror flagged
  everything after the first block.
- A header section without the blank line before the data ends at the
  first line that is not a header, instead of turning that line `invalid`.
