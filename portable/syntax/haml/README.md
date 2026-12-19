# Haml

`mode(resolve~)` is CodeMirror's `haml`. At the start of a line, `!!!` is
a doctype (tag), `%name` a tag, `#id` and `.class` attributes, `/` a
comment, `-#` a silent comment, and `-` or `=` start Ruby that runs to
the end of the line and on to the next after a trailing `,`. After a tag
or attribute, `{...}` and `(...)` are Ruby up to the first closing
bracket outside a string (so `{data: {id: 42}}` ends at the first `}`, as
in CodeMirror). Lines indented under a comment are comments. Everything
else is `htmlmixed`, whose state is kept while Haml and Ruby interrupt
it, and Ruby keeps one state across all its parts, as in CodeMirror.

Not copied from CodeMirror:

- Only Haml's own comments (`/`, `-#`) make the more indented lines below
  them comments. CodeMirror also did it after an HTML comment or a Ruby
  `#` comment, so `- x # note` turned the whole indented body into a
  comment.
- A Ruby line continues only when its last character other than spaces
  is `,`; CodeMirror also continued it after any line ending in spaces.
- The end of `{...}` and `(...)` attributes is found by skipping strings,
  `'...'` and `"..."` whose `#{...}` holds code with its own strings and
  braces, rather than by asking Ruby's state, so a `}` inside a `%w{}`
  literal or a regular expression ends them.

Filters (`:css`, `:javascript`) stay plain text, as in CodeMirror.

## Comparison with CodeMirror (266 of 323 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → variable+readonly | 30 | Hash keys (`lang:`) are Ruby symbols, as in the `ruby` package |
| gap → punctuation | 11 | Ruby brackets and separators are typed |
| variable → function | 9 | A call (`item_path(`) is a function |
| variable+builtin+readonly → escape | 5 | `&amp;` is an escape, as in the `xml` package |
| operator → punctuation | 2 | Ruby's `.` is punctuation |
