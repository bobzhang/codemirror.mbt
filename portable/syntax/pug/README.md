# Pug

`mode(resolve~)` is CodeMirror's `pug` (also named `jade`). Pug's own
syntax follows CodeMirror's rules in their order: tags, `#id` and
`.class`, attributes in `(...)`, `doctype` (meta), comments and the lines
under them, keywords (`if`, `unless`, `else`, `case`, `when`, `default`,
`each ... in`, `for`, `while`, `mixin`, `block`, `append`, `prepend`,
`extends`, `include`, `yield`, `&attributes`), mixin calls `+name(...)`
and `+#{...}(...)`, `| text` and inline text (strings), `:` and `.`.

JavaScript highlights the code after `-`, `=` and `!=`, the expressions
after keywords, attribute values, mixin arguments and `#{...}`. CodeMirror
fed JavaScript token by token and asked it, or tried to compile the value
so far, where each expression ends; here the lexer finds the end itself
(the matching bracket, or the `:` after `when`, outside strings, template
literals, regular expressions and comments, with `${...}` read as code;
or a name or string after a complete attribute value) and JavaScript sees only that text, from its initial state. Values,
arguments and interpolations may span lines.

The block indented under `script.`, `style.` or a filter such as
`:markdown` is JavaScript, CSS or the filter's language, which sees the
lines from two columns past the opener; a block whose language is
unknown is strings. A line starting with `<` is `htmlmixed`, and so are
the lines indented under it.

Not copied from CodeMirror:

- CodeMirror never reset its "rest of line is HTML" flag, so after the
  first `<...>` line every later line lost its highlighting after its
  first token. Here the flag lasts one line (the sample's last six lines
  differ for this reason).
- `#id` and `.class` are attributes, as in Haml and Slim; CodeMirror styled
  them `builtin` (a type) and `qualifier` (meta). A filter name is meta,
  not `atom`; `:` and `.` are punctuation.
- A `script`'s `type` is its value's last string, as in CodeMirror, and
  stays the attribute's on a line that starts with the `=`: CodeMirror read
  that line's indentation as another attribute name, forgot the `type`, and
  made `script(type\n  ="text/plain").` JavaScript.
- Arguments and `#{...}` end at the bracket that closes them outside
  strings, template literals, regular expressions and comments, on any
  line; CodeMirror lost track at a `)` or `}` in a comment or in a
  template literal over lines, and in `#{/a\//}`.

## Comparison with CodeMirror (425 of 539 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 37 | JavaScript and CSS punctuation, Pug's `.` and `:` |
| gap → string, keyword, meta, heading, tag, number, variable, operator | 42 | The lines after the `<div>` line, which CodeMirror left plain |
| meta → attribute, type+builtin → attribute | 13 | `#main.big.red` |
| variable → function | 7 | Calls (`bar(`, `list(`) |
| tag → punctuation | 5 | HTML brackets |
| variable → property | 5 | `user.admin` |
| keyword → variable+builtin+readonly | 3 | CSS `red` |
| property → variable | 1 | `{a: ...}` in an attribute value starts JavaScript at a statement, so `a` reads as a label |
| variable → variable+declaration | 1 | `var x` |
