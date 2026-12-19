# Pug

`mode(resolve~)` is CodeMirror's `pug` (also named `jade`). Pug's own
syntax follows CodeMirror's rules in their order: tags, `#id` and
`.class`, attributes in `(...)`, `doctype` (meta), comments and the lines
under them, keywords (`if`, `unless`, `else`, `case`, `when`, `default`,
`each ... in`, `for`, `while`, `mixin`, `block`, `append`, `prepend`,
`extends`, `include`, `yield`, `&attributes`), mixin calls `+name(...)`
and `+#{...}(...)`, `| text` and inline text (strings), `:` and `.`.

JavaScript (`../javascript`, which Pug depends on) highlights the code
after `-`, `=` and `!=`, the expressions after keywords, attribute values,
mixin arguments and `#{...}`. CodeMirror fed JavaScript token by token and
asked it, or tried to compile the value so far, where each expression ends.
Here JavaScript's own lexer finds the end of mixin arguments, `#{...}` and
`when`'s expression: started at `@javascript.expression`, it stops before
the `)`, `}` or `:` that closes them, so a division, a regular expression,
a template literal's `${...}` or a ternary's `:` is read as JavaScript reads
it, on any line. An attribute value ends by Pug's rules, which this lexer
does not know (`a(x=f(y) disabled=true)` ends `x`'s value at the space
before a name): the matching bracket, or a name or string after a complete
value. Brackets and quotes in strings and comments do not count, nor in a
regular expression: a `/` starts one where an operand may (after an
operator, or after a keyword that JavaScript's lexer reads an expression
after, such as `typeof` or `else` but not `of`), if it ends on the same line
with its parentheses balanced. JavaScript's own rules say what is a space and what is a name. JavaScript highlights that text as an expression. Values, arguments
and interpolations may span lines.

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
  template literal over lines, and in `#{/a\//}` after JavaScript that
  left its state where a division would follow (it never reset that
  state).
- `+m(name = ...)` passes named attributes only for a lone `=`: CodeMirror
  also took `+m(x => f(x))` and `+m(a == b)` for attributes, and read the
  rest by attribute rules.

JavaScript's lexer reads a `/` as a division where it does in a JavaScript
file, which in these places is wrong:

- after the `)` of `if (...)`, `while (...)` or `for (...)`;
- in a `{` block after `case x:` or a label, which it reads as an object;
- after a function or class expression's `}`, which it reads as a
  statement's end, so `/` starts a regular expression.

In `+m(() => { if (x) /a\//.test(s) })`, for example, the `//` starts a
comment and the arguments stay open on the next lines, until a `)` closes
them. Wrapping the expression in parentheses, `if (x) (/a\//)`, avoids it.

Inside arguments, attribute values, `#{...}` and `when`, JavaScript does not
look past the expression for an arrow's `=>`, since the rest of the line is
Pug's, so parenthesized arrow parameters (`(a) => a`) are plain variables.

## Comparison with CodeMirror (426 of 539 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 37 | JavaScript and CSS punctuation, Pug's `.` and `:` |
| gap → string, keyword, meta, heading, tag, number, variable, operator | 42 | The lines after the `<div>` line, which CodeMirror left plain |
| meta → attribute, type+builtin → attribute | 13 | `#main.big.red` |
| variable → function | 7 | Calls (`bar(`, `list(`) |
| tag → punctuation | 5 | HTML brackets |
| variable → property | 5 | `user.admin` |
| keyword → variable+builtin+readonly | 3 | CSS `red` |
| variable → variable+declaration | 1 | `var x` |
