# Vue

Use `@vue.tokenize` for a single-file component or retain a `@vue.State`
across calls to `tokenize_line`. Output offsets count UTF-16 code units
and every span ends at a Unicode scalar boundary.

Vue uses HTMLMixed to recognize tags and apply its normal JavaScript and CSS
rules. Its additional tag rules select CoffeeScript, Sass, SCSS, Less,
Stylus, Handlebars, nested Vue components, and HTML templates with mustache
expressions. The browser resolves Pug through CodeMirror's registered modes.
Standalone treats Pug template bodies as plain text by default. To highlight
them, supply a stateful `@htmlmixed.EmbeddedMode` from `resolve_mode` when
the requested name is `"pug"`.


Custom HTML tag names are looked up by their Unicode lowercase spelling.
Literal closing names use CodeMirror’s non-Unicode-regexp case comparison on
UTF-16 units. The portable casing tables use Unicode 18 across targets.
