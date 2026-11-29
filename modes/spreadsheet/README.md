Spreadsheet formula strings can continue across lines. The MoonBit scanner also
consumes U+2028 and U+2029 inside a string. The pinned CodeMirror 5 mode can
loop on these characters when they occur at the start of a string chunk,
because its JavaScript dot expression consumes no input.
