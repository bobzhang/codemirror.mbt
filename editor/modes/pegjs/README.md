# PEG.js

The browser adapter delegates JavaScript actions to the editor’s JavaScript mode. Standalone callers can import `bobzhang/codemirror-lang/modes/pegjs`. Their tokenizer uses the MoonBit JavaScript parser and returns line-relative UTF-16 ranges at complete character boundaries.

The pinned CodeMirror mode can loop indefinitely when U+2028 or U+2029 starts a chunk in a quoted literal or block comment. The MoonBit scanner consumes the separator and continues to the closing delimiter. An empty character class still yields the raw editor callback that exits the class without consuming its closing bracket. Standalone tokenization retries that transition at the same position.
