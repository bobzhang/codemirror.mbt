# XML and HTML

`mode(html~, match_tags~)` is XML, or HTML with `html=true`, as a
`Mode[State]`. The registry names XML `xml`, `xsl`, `xslt`, `xsd`, `svg`,
`rss` and `plist`, and HTML `html`, `htm` and `xhtml`.

Tag names are tags and their `<`, `</`, `>` and `/>` are punctuation.
Attribute names are attributes, `=` is an operator and values are strings,
with entity references (`&amp;`, `&#x1F;`) as escapes in values and text.
Comments are comments; processing instructions and declarations
(`<!DOCTYPE ...>`, with an internal subset) are meta; a CDATA section is a
string between meta delimiters. Text is plain. Every construct may span
lines.

HTML differs from XML in three ways. Attribute values may be unquoted (in
XML they are invalid). Names are case-insensitive. And the content of
`script`, `style`, `textarea` and `title` is raw text that ends only at its
end tag. Raw text is plain here; `mode(content=...)` hands the content of
chosen elements to other languages, which is how `htmlmixed` highlights
`script` and `style` as JavaScript and CSS (see `../htmlmixed`).

## The state, and the open-element stack

By default the state is the lexical context alone: text, inside a tag,
inside a quoted value, a comment, CDATA, an instruction, a declaration, or
HTML raw text. A tag's name is kept only for HTML raw-text elements, so the
states are few and bounded, and an edit re-tokenizes only the lines whose
lexical context it changes.

`match_tags=true` adds the stack of open elements to the state, and an end
tag that closes no open element is invalid. HTML's void elements and
implied end tags (`<li>` closes an open `li`, a block element closes an open
`p`, and the rest of CodeMirror's table) are followed. The stack is
unbounded, and it changes at every start and end tag, so:

- every line between two tags has its own state, and the tokenizer interns
  one state per distinct stack it sees;
- an edit that opens or closes an element changes the state of every line
  after it, so re-tokenizing cannot stop before the end of the document.
  `retokenize_test.mbt` shows this: inserting `<extra>` into a nine-line
  document re-tokenizes one line without the stack and nine with it.

Mismatched tags are a structural check, better made by a parser over the
whole document than by a line tokenizer, so the registry uses the default.
CodeMirror's XML mode always kept the stack, mainly for indentation.

## Comparison with CodeMirror

### XML (328 of 410 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → punctuation | 26 | `<`, `>`, `</` and `/>` are punctuation; CodeMirror styled them `tag bracket` |
| variable+builtin+readonly → string | 22 | CDATA content is a string; CodeMirror styled the section `atom` |
| variable+builtin+readonly → meta | 12 | The CDATA delimiters are meta |
| invalid → tag | 7 | An end tag after an unclosed start tag is a tag: the start tag ends at the `<` |
| gap → operator | 7 | `=` is an operator |
| variable+builtin+readonly → escape | 5 | Entity references are escapes |
| invalid → punctuation | 3 | The brackets of that end tag |

### HTML (5800 of 6802 units agree)

CodeMirror's `html` is `htmlmixed`, which embeds JavaScript and CSS. All
differences but the first and third come from the script and style blocks,
which are raw text here.

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → punctuation | 551 | Tag brackets are punctuation |
| property → gap | 126 | CSS and JavaScript property names in raw text |
| gap → operator | 110 | `=` is an operator |
| variable+builtin+readonly → gap | 65 | CSS values in raw text |
| meta → gap | 40 | CSS class selectors in raw text |
| number → gap | 34 | CSS numbers in raw text |
| type+builtin → gap | 31 | CSS id selectors in raw text |
| keyword → gap | 21 | JavaScript keywords and CSS color names in raw text |
| variable → gap | 14 | JavaScript names in raw text |
| variable+declaration → gap | 8 | JavaScript declarations in raw text |
| operator → gap | 2 | JavaScript `=` in raw text |

XML and HTML also differ where the samples have no example:

- Without `match_tags`, a mismatched end tag is not marked.
- An attribute value or a tag may span lines; CodeMirror allowed that too.
- A `<` that starts no tag, and a `&` that starts no entity, are plain text.
