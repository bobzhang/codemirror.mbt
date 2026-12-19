# XQuery

XQuery 3.1 with its XML constructors as a `Mode[State]`, registered as
`xquery`, `xq` and `xqy`.

## State

`State` is a list of open constructs, innermost first; an empty list is
plain XQuery. A `Frame` is one of:

- `Comment(depth)`: `(: ... :)` comments nest.
- `Str(quote)`: a string literal.
- `StartTag`: inside `<name ...`, among the attributes.
- `AttributeValue(quote)`: an attribute value, where `{ }` embeds
  expressions.
- `Content`: an element's content, up to its end tag, where `{ }` embeds
  expressions.
- `Block`: a `{ }` block of expressions.
- `XmlComment`, `Cdata`, `ProcessingInstruction`.

Element names are not kept: any end tag closes the innermost element.

## Tags

| Construct | Tag |
| --- | --- |
| A name before `(`, unprefixed or with `fn:`, `math:`, `map:`, `array:` | function+builtin |
| A name before `(` with another prefix (`local:greet`) | function |
| The name after `declare function` | function+declaration |
| The variable after `for`, `let`, `some`, `every`, `at` and `declare variable`, and parameters of `declare function` | variable+declaration |
| `xs:` types | type+builtin |
| The prefix after `declare namespace` | meta+declaration |
| A word before `::` (an axis) | keyword |
| `@name` | attribute |
| Keywords that take parentheses (`if (`, `element()`) | keyword |
| Annotations `%public` | meta |
| Tags `<a`, `>`, `/>`, `</a>` | tag |
| Attribute names | attribute |
| Entity and character references, doubled quotes, `{{` and `}}` | escape |
| `<![CDATA[...]]>` | string |
| Element text | gap |
| Brackets, braces, `,`, `;`, `::` | punctuation |
| `:=`, `=`, `/`, `//`, `>` and other symbols | operator |

`<` starts a tag only right before a name; `$a < $b` stays an operator.

## Comparison with CodeMirror (251 of 437 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → type+builtin | 38 | `xs:integer` and the other `xs:` types are built-in types; CodeMirror styled them as atoms |
| gap → punctuation | 33 | Brackets, braces and `,` are typed now |
| variable → variable+declaration | 15 | `declare variable $limit`, the parameter `$name`, `for $b` and `let $p` bind variables |
| variable+declaration → function+builtin | 15 | `concat(`, `doc(` and `string(` call built-ins; CodeMirror's `variable def` maps to a declaration |
| keyword → operator | 12 | `=`, `:=`, `/` and `//` are operators |
| variable+declaration → function | 11 | `local:greet(` calls a user function |
| variable+declaration → function+declaration | 11 | `declare function local:greet` defines it |
| variable → attribute | 10 | `@available` selects an attribute |
| variable+builtin+readonly → number | 9 | Numbers are numbers, not atoms |
| keyword → function+builtin | 8 | `not(` and `empty(` are functions |
| variable → string | 6 | The map keys `"a"` and `"b"` are strings; CodeMirror took `"a":` for a variable |
| variable → punctuation | 4 | `;` |
| string → attribute, string → variable, string → punctuation, string → operator | 8 | `{ $b/@id }` inside an attribute value is an expression |
| variable → number | 2 | `e1` belongs to the double `1.5e1` |
| variable → operator | 2 | The `:` of a map entry |
| variable → meta+declaration | 2 | `declare namespace ex` declares the prefix `ex` |
