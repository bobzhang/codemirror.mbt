# Tiki

`mode()` is Tiki wiki markup as a `Mode[State]`; `tokenizer` is it erased.
The registry names it `tiki` and `tikiwiki`.

At the start of a line, `!` headings are headings, and list markers
(`*`, `#`, `+`) and `---` rules are punctuation. Inline, `__bold__` is
strong, `''italic''` and `===underline===` are emphasis, `--deleted--` is
deleted, `-=title=-` is a heading, `-+monospace+-` is a string, and
`((Wiki Page))` and `[url|label]` are links. Table bars (`||`, `|`) and the
`::` and `^` around centered text and boxes are punctuation, with their
content left as prose. `~np~` and `~pp~` sections are meta delimiters
around raw text (a string for `~pp~`). A plugin (`{NAME(param="v")}`) is a
tag with attribute parameters, operators and string values. Tables,
raw sections and plugin calls continue on the next line; the state says
which are open. Centered text and boxes change no token, so they are not
state.

## Comparison with CodeMirror (125 of 291 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| comment → gap | 25 | Table cells and centered text are prose (CodeMirror: `comment`) |
| string → heading | 21 | Headings and title bars; CodeMirror's `header string` maps to a string |
| type → link | 20 | `[url\|label]` is a link |
| punctuation → gap | 20 | Only a list marker is punctuation, not the item's text |
| keyword → attribute | 19 | Plugin parameter names are attributes |
| gap → emphasis | 15 | `===underline===` (CodeMirror's `tw-underline` maps to nothing) |
| comment → punctuation | 13 | Table bars and `::` |
| variable → link | 12 | `((WikiLink))` is a link |
| invalid → deleted | 11 | `--deleted--` is deleted text, not an error |
| meta → gap | 7 | `~np~` text is raw prose; only the delimiters are meta |
| gap → punctuation | 2 | The `^` around a box |
| string → punctuation | 1 | `,` between plugin parameters |
