# Properties and INI

`mode()` is Java properties and INI files as a `Mode[Bool]`; `tokenizer` is
it erased. The registry names it `properties` and `ini`.

A line is a comment (`#`, `!` or `;` first), a `[section]` header, or an
entry. A section name is a heading with punctuation brackets, and a comment
may follow it. An entry's key is a property, its `=` an operator or its `:`
punctuation, and its value a string with its escapes (`\t`, `\u00e9`). A
value that ends in a backslash continues on the next line: the state is
whether the next line continues a value.

## Comparison with CodeMirror (25 of 72 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| quote → string | 20 | Values are strings; CodeMirror styled them `quote` |
| variable+declaration → property | 16 | Keys are properties |
| variable+declaration → gap | 5 | Text after a section header is not a key |
| gap → operator | 2 | `=` is an operator |
| heading → punctuation | 2 | The brackets of a section header |
| quote → escape | 1 | The backslash that continues a value |
| gap → punctuation | 1 | `:` is punctuation |

Properties also differ where the sample has no example: escapes in values
are escapes, an escaped `\=` or `\:` does not end a key, and a comment after
a section header is a comment.
