# TiddlyWiki

`mode()` is TiddlyWiki Classic markup as a `Mode[State]`; `tokenizer` is it
erased. The registry names it `tiddlywiki`.

At the start of a line, `!` headings are headings and `>` lines quotes.
List, definition and table markers and `----` are punctuation, and a table
header cell (`|!Name|`) is a heading. `<<<` quote-block lines are quotes,
`{{{` and `}}}` code-block fences are meta, and the plugin code-section
markers (`/***`, `//{{{`) are comments. Inline, `''bold''` is strong,
`//italic//` and `__underline__` are emphasis, and `--strike--` is deleted.
`{{{code}}}` and code blocks are strings, `/% comments %/` are comments,
and links (`[[link]]`, URLs, WikiWords, `@space`) are links. `~WikiWord` is
an escape and a word, and `&amp;` is an escape. A macro call is punctuation
`<<` `>>` around a function name, with its quoted arguments as strings.
Code blocks, unclosed code, comments, formatting and macro calls continue
on the next line; the state says which is open.

## Comparison with CodeMirror (254 of 353 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| comment → string | 25 | Code is a string, as in Markdown |
| gap → emphasis | 13 | `__underline__` has no tag of its own; emphasis is closest (CodeMirror's `underlined` maps to nothing) |
| keyword → function | 13 | Macro names are functions |
| gap → punctuation, heading → punctuation | 13 | Table `\|` and macro `<<` `>>` |
| gap → link | 8 | `[[link]]` is a link (CodeMirror: brackets only) |
| comment → meta | 6 | Code-block fences |
| gap → quote | 5 | A `>` line's text is a quote, not just its marker |
| gap → function | 5 | An unknown macro's name |
| comment → punctuation | 5 | List and definition markers |
| number → gap, string → gap | 5 | Numbers and `"` in prose are prose |
| gap → escape | 1 | `~` stops a WikiWord |
