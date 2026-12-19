# mbox

Mailbox files (RFC 4155) and single messages (RFC 5322) as a `Mode[State]`.
The state is whether a line is at the start of the document, in a
message's headers (and after which kind of field, so a folded line is
styled like its field), or in a body.

- The envelope line `From address date` is `meta`, with the address a
  `link`.
- Field names are `property`, their `:` `punctuation`. `Subject` is a
  `heading`; address fields style `<addr>` and bare addresses as `link`
  and display names as `string`; other values are `string`.
- After an envelope line any `Name:` line is a header; at the start of the
  document only the standard RFC 5322 names start the headers.

## Comparison with the CodeMirror mode (42 of 111 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → meta | 23 | The envelope `From` and date are message metadata, not constants |
| string → link | 21 | Addresses are links; CodeMirror's `string link` mapped to string |
| variable+builtin+readonly → property | 21 | A field name is a property |
| variable+builtin+readonly → punctuation | 4 | The `:` after a field name |

The mode also differs where the sample has no example: a body line such
as `Subject: x` stays body text. CodeMirror took any standard field name
in a body for a new header.
