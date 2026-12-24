# Typst

`mode(resolve=…)` is Typst as a `Mode[State]`. The registry names it `typst`
and `typ`. CodeMirror 5 has no Typst mode, so there is nothing to compare it
with; it follows the lexer and parser of the Typst compiler.

A document is markup, with math between `$`s and code after `#`, and each
holds the others to any depth. The state is that nesting, plus the block
comment, string or raw text a line ends in.

**Where code after `#` ends:**
- `#let`, `#set`, `#show`, `#import`, `#include` and `#return` run to the end
  of the line, a `;`, or the `$` that closes the math around them. Open
  brackets and block comments carry them over lines.
- `#if`, `#for` and `#while` run through their body, and an `#if` through an
  `else` on the line where the body ends.
- Anything else is a name or a literal with the calls, content and fields
  attached to it. `#name.first, hi` ends before the comma, and `#price，` before
  the full-width one. `#context` takes the expression after it.
- A `#` with no expression after it is text.

**Tags:**
- **Markup:** headings are `heading`, `*strong*` and `_emphasis_` are `strong`
  and `emphasis` across the lines of a paragraph, and list markers are
  `punctuation`. The term of `/ Term: description` is `strong`. Labels,
  references and bare URLs are `link`. Escapes and shorthands (`--`, `...`,
  `~`) are `escape`.
- **Code:** a `#` takes the tag of what follows it. A called name is a
  `function`, and the names that `let`, `for` and `as` bind are declarations.
  A named argument or parameter is an `attribute`, a dictionary key and a field
  a `property`. `none`, `auto`, `true` and `false` are constants.
- **Math:** `$` is a `keyword`, as in `stex`. Names and letters are `variable`,
  or `function` before `(`, and quoted text is a `string`. Brackets are plain,
  since they need not match (`$[0, 1)$`).
- **Raw text** is a `string`. With three or more backticks, the backticks and
  the language name are `meta`, and the text is highlighted in that language
  when `resolve` knows it. Lines lose the indentation of the opening line.

An unclosed bracket in code ends with the content or block around it: in
`#text[a #g(b ] c`, the `]` closes the content.

It folds sections by their headings, brackets of code and content, block
comments, runs of `//` comments and `// #region`s. A heading inside content
folds up to the end of that content. There are no indentation rules: a line
keeps the indentation it has.
