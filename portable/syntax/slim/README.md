# Slim

`mode(resolve~)` is CodeMirror's `slim`, a port of its state machine. A
line starts with a tag (`p`, `#id`, `.class`, attributes `a="x"` or in
`(...)`, `[...]` or `{...}`, a `*` splat), `|` or `'` text, `<` HTML, `/`
a comment, `-`, `=` or `==` Ruby, `doctype`, or a filter such as
`javascript:`. After a tag come its text, `=` Ruby, or `:` and another
tag. Text (as `htmlmixed`, with `#{...}` as Ruby), comments and filters
continue on the lines indented under them; attributes in brackets may
span lines; a Ruby line continues after a trailing `\` or `,`, and a
quoted attribute value after a trailing `\`. A filter's language sees its
lines from the filter's indentation, set by its first line, so deeper
indentation is the language's own. Text after the filter's name is the
filter's first line and sets its indentation at that text's column, as in
CodeMirror, so the lines after it stay in the filter only when indented at
least as far.

Attribute values are strings (with `#{...}`), `true`, `false`, `nil`, or
Ruby up to a space outside brackets and strings, each from Ruby's initial
state. Filters map to the registry's languages: `ruby`, `javascript`,
`css`, `sass`, `scss`, `less`, `styl` (Stylus), `coffee`, `markdown`,
`textile` and `erb`; the others are plain.

Not copied from CodeMirror:

- A Ruby value inside brackets ends at the closing bracket; CodeMirror let
  Ruby read it, so `a(href=url)` left the attributes open.
- In a filter, `#{...}` is Ruby wherever it appears; CodeMirror checked
  only at the start of the filter language's tokens, so not inside its
  strings.
- A Ruby line continues when its last character other than spaces is `,`
  (CodeMirror needed the `,` to end the line).

## Comparison with CodeMirror (248 of 270 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → function | 9 | A call (`item_path(`) is a function |
| gap → punctuation | 6 | Ruby and JavaScript punctuation |
| attribute+declaration → attribute | 5 | `#main` is an attribute like `.container`; CodeMirror added `def` |
| operator → punctuation | 2 | Ruby's `.` |
