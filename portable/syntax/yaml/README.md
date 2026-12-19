# YAML

`mode()` is YAML as a `Mode[State]`; `tokenizer` is it erased. The registry
names it `yaml` and `yml`.

Keys are properties. A plain scalar is typed by its form, as in the YAML 1.2
core schema: a number, a keyword (`true`, `false`, `null`, `~`, and YAML
1.1's `yes`, `no`, `on`, `off`), or else a string. Quoted scalars are strings
with their escapes. `&anchor` declares a variable, `*alias` reads one, and
`!tag` is a type. Indicators (`:`, `-`, `?`, `,`, brackets, `|`, `>`) are
punctuation; `---`, `...` and `%` directives are meta.

The state between lines is small and bounded:

| Field | What it holds |
| --- | --- |
| `block` | Plain, a block scalar with the column of its parent node, or a quoted scalar left open with its quote |
| `flow` | How many flow collections (`[`, `{`) are open |

A block scalar continues over blank lines and lines indented past its
parent node: the key or `-` it belongs to. A quoted scalar continues to its
closing quote, as YAML allows.

## Comparison with CodeMirror (38 of 114 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → property | 26 | Keys are properties; CodeMirror styled them `atom` |
| meta → punctuation | 20 | `:`, `-` and flow brackets are punctuation |
| gap → string | 16 | Plain scalars are strings unless they are numbers or keywords |
| gap → variable+declaration | 7 | `&anchor` defines an anchor |
| variable+declaration → meta | 6 | `---` and `...` mark documents; CodeMirror styled them `def` |
| gap → property | 1 | A key inside a flow mapping, `{a: 1}`, is a property too |

YAML also differs where the sample has no example:

- Quoted scalars may span lines; CodeMirror ended them at the line end.
- `*alias` is a variable and `!tag` a type; CodeMirror styled aliases like
  anchors and left tags plain.
- Numbers follow the core schema (`0x1F`, `0o17`, `.inf`, `.nan`, `1_000`);
  CodeMirror also took `1,000` for a number.
- A block scalar ends at the first line indented no further than its parent
  node, which may be a `-` or a key after it on the line. CodeMirror
  compared with the indentation of the key's line.
- `#` starts a comment only at the start of a line or after a space, as in
  CodeMirror; inside a block scalar it is text.
