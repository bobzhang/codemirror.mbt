# Template languages

Eight template languages overlay their own tags on HTML: `handlebars`
(also `hbs` and `mustache`), `django`, `jinja2` (`jinja`, `j2`), `twig`,
`smarty`, `soy`, `tornado` and `velocity` (`vm`, `vtl`). Each has its own
package. This package holds what they share:

- `Base`, the language the text between template tags is highlighted in.
  The mode looks it up by name the first time it needs it, from its line
  function, never while the registry builds: `htmlmixed` when the registry
  has it, else `html`, else plain text. The answer is remembered, a missing
  base included, since a registry never changes. `Base::embed` runs the base
  over one stretch of text with `TokenSink::embed` and hands back its state,
  with `None` for the base's initial state, so a template state is the same
  whether or not the base has been resolved yet.
- `curly`, the engine of the `{{ }}`, `{% %}` and `{# #}` family, which
  Django, Jinja2, Twig and Tornado configure with a `Dialect`.

Handlebars, Smarty, Soy and Velocity have engines of their own.

## How a template line is read

As CodeMirror's multiplexing mode does, the template engine finds its own
tags and gives the base language only the text between them. The base's
`TokenizerState` lives in the template's state and carries from one stretch
to the next and from line to line, so `<a href="{{ url }}">` is one HTML
attribute value around a template tag, and equal template states still mean
the rest of the document tokenizes the same way. A line that is all text,
a blank one included, reaches the base whole; an empty stretch between two
tags does not reach it at all. What the base cannot know across a tag ends at
the tag: a JavaScript `//` comment that a tag interrupts does not go on after
it. The base sees no following lines (they hold template syntax), and the
template modes declare no lookahead.

Template syntax that spans lines keeps its place in the state: comments,
tags (and strings inside them), Jinja's bracketed line statements, Velocity's
parameter lists, and the blocks whose content is not parsed:
`{% comment %}` and `{% verbatim %}` in Django, `{% raw %}` in Jinja2,
`{% verbatim %}` and `{% raw %}` in Twig, `{{{{raw}}}}` in Handlebars,
`{literal}` in Smarty and Soy, and `#[[ ]]#` in Velocity. The content of a
raw block is base text; a comment block is a comment.

Soy also switches the base: `kind="css"`, `"js"` or `"text"` on a
`template`, `deltemplate`, `element`, `let` or `param` makes its content CSS
(`css`), JavaScript (`javascript`) or plain text until the matching end tag.
The state keeps a stack of these block commands while they are open, each
with the kind and base state to return to when its `kind` switched them, so
a nested `{let}` without a `kind` ends only itself. As in CodeMirror, a
`kind=` whose value is on the next line does not switch.

## Tags

Delimiters (`{{`, `%}`, `{`, `}}}`) are `tag`, Soy's command delimiters and
names are `keyword` (as in CodeMirror), comments are `comment`. Inside tags:
a statement's name (`{% for`, `{if`, `{{#each`, `#foreach`) and the
language's keywords are `keyword`; variables `variable`; `true`, `false`,
`none` and the like `variable+builtin+readonly`; a name after `.` (or Smarty's
`->`, `$x@index`) `property`; a filter or modifier after `|`, and a name
called with `(`, `function`; a name given a value with `=` `attribute`;
numbers, strings, operators and punctuation as usual. Declarations (Soy's
template, parameter and variable names) are `variable+declaration`, and Soy
parameter types `type`.

## Differences from CodeMirror

`../../golden/compare_template_test.mbt` lists every difference on the
golden samples in `../../golden/__snapshot__/compare-<language>.txt`. They
fall into these groups, all intended:

| Difference | Languages | Why |
| --- | --- | --- |
| gap → HTML tags | handlebars, twig, smarty, jinja2, velocity | CodeMirror's modes for these left the text plain unless given a base mode; here the text is HTML |
| tag → HTML tags | django, tornado, soy | CodeMirror's overlay painted HTML delimiters `tag bracket`; the native `html` mode makes them punctuation |
| gap or keyword (`null` style) → operator, punctuation | django | CodeMirror's Django overlay marked operators and white space `null`, which the style table reads as a keyword |
| variable → punctuation, number, property, function | jinja2, twig | CodeMirror read Jinja and Twig tags almost a character at a time and called most of it `variable` |
| string, keyword → variable, function, comment | tornado | CodeMirror's Tornado mode made everything inside a tag a string and found keywords even inside words; here tags are Python expressions, and `{# #}` and `{% comment %}` are comments |
| tag → keyword | smarty | `{if}` and the other statement names are keywords, not markup tags |
| qualifier (meta) → function | smarty | Modifiers are functions, as filters are in the other modes |
| attribute → gap | smarty | With Smarty 3's auto-literal, the default, `{ not smarty }` is text: a `{` followed by white space opens no tag, so inline CSS and JavaScript stay HTML. `mode(auto_literal=false)` is Smarty 2 |
| variable → attribute, operator | handlebars | A hash argument `name=value` is an attribute; `=` an operator, not an atom |
| gap → variable | handlebars | `{{{expr}}}` holds an expression, which CodeMirror left plain |
| atom → number | soy | Numbers are numbers |
| builtin (type) → variable, property, function | velocity | References are variables; CodeMirror's `builtin` reads as a built-in type |
| meta → base text | velocity | The content of `#[[ ]]#` is template text, highlighted as HTML |

Behaviour of CodeMirror's modes that was not copied:

- Soy: CodeMirror tracks which variables each template declares and marks
  an undeclared `$name` as an error. That needs every declaration in the
  state; here `$name` is a variable wherever it appears.
- Jinja2: CodeMirror opens a line statement at any `#` in the text, so
  `<a href="#top">` started one. Here `#` and a space must be a line's
  first non-blank characters. `##` still starts a comment anywhere.
- Smarty: `{literal}` content is not parsed (CodeMirror parsed it), and the
  default is Smarty 3's auto-literal (CodeMirror's default was Smarty 2).
- Handlebars: a `{{!-- --}}` comment ends at `--}}`, not at the first `}}`,
  and `\{{` is literal text. As in Handlebars' own lexer, the escape covers
  two braces: `\{{{{raw}}}}` is the text `{{`, the mustache `{{raw}}` and
  the text `}}`. Inside a raw block a backslash escapes nothing, so
  `\{{{{/raw}}}}` still ends it.
- Django: `is` is a keyword in statements, as `{% if x is None %}` has been
  valid since Django 1.10; CodeMirror's Django mode predates it.
- Velocity: numbers, operators and quotes in plain text stay text;
  CodeMirror tokenized them as if all of the text were code.
- Django's `{# #}` and Tornado's tags are allowed to span lines, as in
  CodeMirror, though the template engines themselves reject that.
