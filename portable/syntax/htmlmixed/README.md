# HTML with JavaScript and CSS

`mode(resolve~)` is CodeMirror's `htmlmixed`: the HTML of
`@xml.mode(html=true)` with the content of `script` and `style` elements
highlighted as JavaScript and CSS. The registry names it `htmlmixed`;
`html`, `htm` and `xhtml` stay the plain HTML of the `xml` package.

The embedding lives in the `xml` package (`@xml.Content`): after the start
tag of an embedding element, the content up to its first `</name>` (spaces
allowed inside, case ignored) is handed to the language that the tag's
attributes choose, with that language's own state carried from line to
line. The embedded language sees its text cut at the end tag, as if the
line ended there. Reading ahead, it sees the next line only up to the end
tag, and nothing when the element ends on the current line, so no line
outside the element decides how its content reads (the native Stylus
looks at the next line's indentation to tell a selector from a
declaration). CodeMirror's CSS, JavaScript and Stylus, the languages
`htmlmixed` embeds, did not read ahead.
`language(name, attributes)` is CodeMirror's table:

- `script` is JavaScript when `lang` contains `javascript` or `babel`, or
  `type` is empty, `module` or a JavaScript MIME type; any other `type` is
  plain text.
- `style` is CSS when `lang` is `css` or `type` is empty or a CSS MIME
  type; any other `type` is plain text.

`attribute(attributes, name)` reads a value as CodeMirror's regular
expression does, quirks included: the value runs to the next quote, so an
unquoted value takes in the attributes after it (`type=text/plain defer`
reads as `text/plain defer`, so plain text), `type=""` is passed over,
names are case-sensitive, and a line break straight after the tag name
hides the first attribute. A start tag
closed by `/>` makes the content plain up to the end tag. The languages
are resolved by name when a tag first needs them; unknown names leave the
content plain. `vue` reuses all of this with its own tags and table.

The state is the HTML state plus, inside a start tag of an embedding
element, the tag's text so far (so an edit to the attributes re-tokenizes
until the choice is made again; past 4096 characters the rest is
not kept), and inside the content, the embedded
language's index and state. The mode reads one line ahead, for embedded
languages that do (Stylus in `vue`).

## Comparison with CodeMirror (6038 of 6802 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → punctuation | 551 | `<`, `>`, `</` and `/>` are punctuation, as in the `xml` package |
| gap → operator | 110 | `=` in attributes is an operator |
| gap → punctuation | 58 | JavaScript and CSS brackets and separators are typed |
| type+builtin → meta | 31 | CSS `#id` selectors are meta, as in the `css` package |
| keyword → variable+builtin+readonly | 10 | CSS value keywords (`white`, `black`), as in the `css` package |
| property → function | 4 | A called method (`push(`) is a function, as in the `javascript` package |

Inherited from the `xml` package: `title` and `textarea` content is raw
text, which CodeMirror tokenized as markup.
