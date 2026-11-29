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

Copying an editor state inside a partial opening tag isolates its content kind.
A fork that selects JavaScript or CSS can therefore finish independently of a
fork that keeps the default HTML. CodeMirror 5 shares the partially built
context, which can leave the other fork without a child mode on its closing tag.

The MoonBit editor preserves its existing signed-cursor slicing when a host
starts a Soy callback before the buffer. For `ab{` at start and position −2, a
child that consumes the visible line sees `ab` and finishes at 2. CodeMirror 5
supplies the empty string and finishes at 0 in this embedding case.
