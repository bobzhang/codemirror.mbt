# PEG.js and Peggy

`mode(resolve~)` is PEG.js and Peggy grammars as a `Mode[State]`; `tokenizer`
is it erased, without a resolver. The registry names it `pegjs` and `peggy`
and passes its own lookup as `resolve`.

A rule name before `=` (or before a display-name string and `=`) is a
declaration, other names are rule references, and a label (`left:`) is an
attribute. Literals are strings and character classes regexps, both with
escapes and an optional `i` suffix; `/`, `=`, `.`, `@`, `$`, `&`, `!` and
the repetition signs are operators.

Code in braces (actions, predicates, the initializer) is JavaScript. The
mode resolves `javascript` on its first action and embeds that tokenizer
between the braces, keeping its state across the lines of a long action.
Without one the code is a string, which is what the golden sample shows
until a JavaScript mode is merged. The grammar, not the embedded tokenizer,
decides where an action ends: it counts braces outside JavaScript strings,
comments, regexp literals and template literals, and follows `${ }`
interpolations inside templates. Whether a `/` starts a regexp depends on
the token before it on the same line. The state is the open grammar comment, or
the open action's depth, lexical context, open interpolations and embedded
state. In a Peggy `import` line, `import`, `as` and `from` are keywords.

## Comparison with CodeMirror (70 of 146 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| keyword → string, variable → string, operator → string, property → string, gap → string | 29 | Action code is a string until a JavaScript mode is registered; CodeMirror embedded its JavaScript mode |
| variable → variable+declaration | 20 | The rule a line defines |
| variable → attribute | 10 | Labels |
| gap → punctuation | 7 | `:`, and the braces around actions |
| gap → operator | 5 | `=`, `/` and `+` |
| gap → regexp | 3 | The body of a character class |
| gap → escape | 2 | `\]` in a class |

The `i` suffix, the `@` pluck operator, `$`, `&{ }` and `!{ }` predicates,
the `{{ }}` global initializer and multi-line actions have no example in the
sample.
