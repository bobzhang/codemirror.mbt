# Slim

Use `@slim.tokenize` for a document or keep a `@slim.State` and pass one
physical line at a time to `tokenize_line`. Tabs expand from the start of
each physical line. Returned spans use UTF-16 offsets and end on complete
Unicode characters.

Slim shares its tag, attribute, interpolation, continuation, and indentation
rules across backends. The editor resolves filters from CodeMirror's mode
registry. Import `bobzhang/codemirror/modes/slim` in the browser editor to
register its bundled child modes and the Stylus completion helper.
Standalone includes Ruby, HTML, JavaScript, CSS, Less, SCSS, Sass,
Stylus, CoffeeScript, Textile, Markdown, and ERB. A filter with no scanner
renders as plain text. Supply `resolve_filter` to install a reader for a
recognized filter name or configure one of the built-in filters. A Markdown
filter can supply its own fenced-language resolver for additional languages.

For a stateful Markdown fence that can contain Slim interpolation, supply
`@markdown.FencedMode::from_reader`. This advances the child only for its
own tokens. For example, pass `line => cmake.raw_line_reader(line)` for a
fresh CMake state. The whole-line fence constructor remains available for
consumers that delegate complete lines.

A custom incremental fence receives one input fragment and signed UTF-16
positions relative to that fragment. A callback that rewinds before position
zero can use `line.physical_view()` to access the physical prefix and add
`start_offset()` before delegating the token to a reader of that prefix.
Markdown keeps the same callback when it retries the token.
