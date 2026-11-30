# Pug

`@pug.tokenize(text)` highlights a document. For incremental highlighting,
create a `@pug.State` and pass physical lines to `tokenize_line` in order.
Pass `next_line` when it is available so a Markdown filter can recognize a
heading from the underline on the following line.
The returned spans use half-open UTF-16 offsets at Unicode scalar boundaries.

Pug attribute values can contain JavaScript, and commas between attributes
are optional. In `div(a=left + right b=done)`, the JavaScript tokenizer
continues past `+` to read `right`. Pug can then read `b` as an attribute.
The same boundary rule runs in the browser, on Native and on Wasm-GC.
It approximates expression completion for highlighting. The original
CodeMirror mode instead asks the JavaScript engine to compile the prefix.

For example, in `div(a=({__proto__: 0, __proto__: 1}) b=done)`
the highlighter can return to Pug and color `b` as an attribute when the
parenthesis closes. JavaScript rejects the duplicate prototype setter, so
the original mode continues coloring `b` as JavaScript.

Use the optional `resolve_filter` callback for additional embedded
languages. It returns a fresh `@pug.Filter` for a block, and the filter
receives the physical line with the start of its content after indentation.
