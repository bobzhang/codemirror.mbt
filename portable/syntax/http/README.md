# HTTP

`http` is a `Mode[State]` for one HTTP/1.x message: a request or status
line, header fields, a blank line, then the body. The state is which of the
three the next line belongs to. Blank lines before the start line are
skipped, and the body runs to the end of the document.

- Request line: the method is a keyword, the request target a link (it is a
  URI) and `HTTP/1.1` a keyword. Text where the version should be is
  invalid.
- Status line: `HTTP/1.1` is a keyword, the status code a number and the
  reason phrase plain text.
- A header field name is a property, its `:` punctuation and its value a
  string. A line starting with a space or tab continues the previous value.
  A line that is not a field is invalid.
- A line of only spaces and tabs counts as blank. The body is plain.

## Comparison with the CodeMirror mode (85 of 112 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → property | 16 | A header field name is a property; CodeMirror used `atom` |
| string → link | 9 | The request target is a URI |
| variable+builtin+readonly → punctuation | 2 | The `:` after a field name is punctuation |

CodeMirror styled the status code by its class (`positive`, `negative`,
which map to inserted and deleted) and an invalid code as an error; here
every status code is a number. The sample's only status line is in the body,
where neither mode reads it.
