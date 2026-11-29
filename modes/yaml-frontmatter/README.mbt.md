# YAML frontmatter

Use `@yaml_frontmatter.tokenize` for a document or keep a `State` across
physical lines. The first token can open YAML with `---`. A line starting
with `---` or `...` returns to the body immediately after the first YAML
token, including the remaining text on that same line. Blank lines before
the first token preserve the opportunity to open a header.

The body defaults to GitHub Flavored Markdown. With streaming input, pass
`next_line` for SETEXT headings. Alternatively, supply a `BodyMode` whose
reader, indentation and blank-line callbacks share your own state. The blank-line callback receives the caller’s tab size. Token
offsets count UTF-16 code units and never split a Unicode scalar.

The standalone GFM body uses its built-in fenced languages. To use another
language, such as HTTP, configure `@gfm.State::new(resolve_fence=...)` and
pass its raw reader and blank-line handler to `BodyMode::new`. The editor
resolves these names through its loaded CodeMirror modes.

An editor wrapper may start before offset zero. In that case the opening
marker follows CodeMirror's substring offset and length. For instance, offset
−3 in `x---` opens YAML. Earlier MoonBit releases treated it as body text.
