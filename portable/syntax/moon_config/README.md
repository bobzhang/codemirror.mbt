# MoonBit build configuration

`mode()` highlights MoonBit's textual `moon.mod`, `moon.pkg` and `moon.work`
files as a `Mode[Unit]`. Its registered names are `moon_config`, `moon.mod`,
`moon.pkg` and `moon.work`.

Nothing spans lines, so every line starts in the same state.

| Text | Tag |
| --- | --- |
| `// ...` | comment |
| `"..."`, with `\` escapes; unterminated, to the end of the line | string |
| `1_000` | number |
| `import`, `for`, `as`, `module`, `package` | keyword |
| `options`, `rule`, `dev_build` | function |
| `true`, `false` | atom (variable+builtin+readonly) |
| `@alias`, `@a/b` | meta, as in MoonBit |
| a bare word before `=` or `:` | property |
| any other bare word | variable |
| `=` | operator |
| anything else | punctuation |

## Ported from openseek

The vocabulary and the tests come from openseek's
`editor/syntax/lang_moon_config` lexer. `moon_config_test.mbt` keeps its
cases with the same sources.

Under the mapping Identifier → variable, Delimiter → punctuation and
Constant → atom, the results agree except for these deliberate differences:

| openseek | Here | Why |
| --- | --- | --- |
| Identifier before `=` or `:` | property | It is a key, as in TOML |
| Type `module`, `package` | keyword | They are declarations, like `import` |
| Operator `as` | keyword | MoonBit's `as` is a keyword |
| Type `@alias` | meta | It is meta in MoonBit |
