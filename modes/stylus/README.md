# Stylus

The editor and standalone tokenizer share the Stylus scanner and indentation
state. `tokenize(text)` returns line-relative, half-open UTF-16 spans, with
boundaries on complete Unicode scalars. Reuse `State::new()` and
`state.tokenize_line(line)` when streaming a template. To query indentation,
pass the trimmed suffix and the full source line to `state.indent(after, line~)`.

The scanner retains CodeMirror 5's token boundaries, including its short
numeric matches and zero-width callback before the closing parenthesis of an
unquoted URL. The standalone span collector advances past that callback.
