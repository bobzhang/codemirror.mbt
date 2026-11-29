# Soy

`@soy.tokenize` returns one array of UTF-16 spans per line. Keep a
`@soy.State` and call `tokenize_line` when reading a document incrementally.
A state tracks template scopes, declared variables, and embedded HTML,
JavaScript, CSS, and plain text. `indent` accepts the text after leading
whitespace and an optional full line for the active HTML mode.

The editor adapter resolves the configured child modes through CodeMirror.
Standalone runs the corresponding built-in MoonBit scanners. A supplementary
character receives the style of its first UTF-16 unit, and each span ends
at a complete character.
