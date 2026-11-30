# Julia

The browser and the standalone tokenizer use the same Julia scanner. Keep a `State` across lines to retain nested block comments, type annotations, string delimiters and indentation scopes.

A Julia character escape such as `'\UFFFFFFFF'` produces an error token, matching the pinned CodeMirror mode. The earlier MoonBit implementation accumulated hexadecimal digits in a signed 32-bit integer and accepted some out-of-range values after overflow.
