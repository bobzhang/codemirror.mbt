# Puppet

`puppet` is a `Mode[State]`. The state is what the next line continues:
code, a `/* */` comment, a single- or double-quoted string, or a heredoc
body, which carries its end tag and whether it interpolates.

- Resource declarations name a type: a built-in type (`package`, `file`,
  `service`, `nagios_*`, ...) before `{` is a built-in type, a defined type
  (`apache::vhost {`) a type. Capitalized names (`Service['x']`, `String`,
  `Optional[Integer]`) are types, built in for core data types and the
  references of built-in resource types.
- The name after `class`, `define` and `type` is a type declaration, after
  `function` a function declaration. Names after `include`, `require`,
  `contain` and `inherits` are class references, typed as types.
- A name before `=>` or `+>` is an attribute, typed as a property.
- `$name`, `$::name` and `$ns::name` are variables. Double-quoted strings
  and heredocs with a quoted tag (`@("END")`) interpolate `$name` and
  `${...}`; `${name}` is a variable as a whole, and in other `${...}` the
  braces are punctuation and the expression is typed inside.
- A name before `(` is a function call. `true`, `false`, `undef` and the
  common `ensure` values (`present`, `absent`, `installed`, `running`,
  `directory`, ...) are constants.
- `/.../` after an operator, a keyword or punctuation other than `)` and
  `]` is a regexp; after a value it is division. `@` and `@@` (virtual and
  exported resources) are meta. Operators include the arrows (`=>`, `->`,
  `~>`) and collectors (`<| |>`, `<<| |>>`).

## Comparison with the CodeMirror mode (141 of 211 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → property | 13 | An attribute before `=>` is a property, not a markup tag |
| gap → type+declaration | 13 | The class name after `class` is a declaration |
| gap → punctuation | 12 | Parentheses, `:`, `,` and `[ ]` are typed |
| variable+declaration → function | 8 | `template('x')` is a call, not a definition |
| type → regexp | 7 | `/regex/` is a regexp; CodeMirror styled it `variable-3`, which maps to a type |
| variable+declaration → type+builtin | 7 | `Service['httpd']` refers to a built-in resource type |
| variable+declaration → type | 6 | `include apache` refers to a class |
| gap → meta | 2 | `@@` exports a resource; CodeMirror's `special` style maps to nothing |
| gap → operator | 2 | The `->` ordering arrow |
