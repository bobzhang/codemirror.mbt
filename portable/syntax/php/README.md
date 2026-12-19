# PHP

PHP as a `Mode[State]`, registered as `php`. Only the code between
`<?php` (or `<?=`, `<?`) and `?>` is highlighted; the text outside is left
as gaps until HTML has a native mode.

## State

`State` is the stack of what is open, innermost first. An empty stack is
HTML. `Php` is the code between the tags; above it may sit a block
`Comment` (doc or not), a `Single` or `Double` (or backquote) string, a
`Heredoc` with its terminator and whether it interpolates (a nowdoc does
not), and `Interpolation` for an open `{$` with its brace depth.

A heredoc's closing line also carries code (`EOT;`), so the heredoc is a
frame of the stack, checked at the start of each line, rather than a list
of pending bodies as in Ruby, Perl and the shell.

## Tags

| Construct | Tag |
| --- | --- |
| `<?php`, `<?=`, `<?`, `?>` | meta |
| `#[Attribute]` | meta |
| `function name` | function+declaration |
| `class`, `interface`, `trait`, `enum` names | type+declaration |
| `const NAME` | variable+declaration+readonly |
| Names after `namespace`, `use`, `extends`, `implements`, `new`, `instanceof` | type |
| Namespaced names `A\B` and capitalized names | type |
| `ALL_CAPS` names | variable+readonly |
| `int`, `string`, `array`, `self` and the other built-in types | type+builtin |
| `strlen`, `count`, `htmlspecialchars` and other common functions | function+builtin |
| A name before `(` | function |
| `->name` | property, or function before `(` |
| `$this` | variable+builtin |
| `true`, `false`, `null` | keyword |
| `/** ... */` | comment+doc |
| `{` and `}` of `{$...}`, escapes | escape |
| Heredocs and nowdocs, with their openers and terminators | string |
| Brackets, `,`, `;`, `::` | punctuation |

## Comparison with CodeMirror (284 of 536 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable → type | 43 | `Illuminate\Support\Str`, `Model`, `JsonSerializable` are classes |
| gap → punctuation | 35 | Brackets, `,` and `;` are typed now |
| tag → gap | 33 | HTML is not highlighted yet |
| type+builtin → function+builtin | 26 | `strtoupper` and `htmlspecialchars` are functions |
| variable+declaration → function+declaration | 16 | The name after `function` is a function |
| variable → type+builtin | 15 | `string` and `int` in signatures are types |
| meta → gap | 14 | `<!DOCTYPE html>` is HTML |
| comment → comment+doc | 13 | `/** */` is a doc comment |
| comment → meta | 12 | `#[Attribute]` is an attribute, not a comment |
| variable+declaration → type | 10 | The `namespace` name |
| variable+builtin+readonly → keyword | 8 | `null` and `true` are keywords |
| string → escape | 6 | `\n` and `\'` |
| variable → variable+builtin | 5 | `$this` |
| variable → property | 4 | `name` in `$this->name` |
| variable+declaration → type+declaration | 4 | The name after `class` is a type |
| variable → variable+declaration+readonly | 3 | `const MAX` declares a constant |
| gap → escape | 2 | The braces of `{$this->name}` |
| gap → operator | 2 | The `:` of a return type, and `.` |
| operator → meta | 1 | The `=` of `<?=` belongs to the tag |

Not in the sample:

- A `//` or `#` comment ends at `?>`, which returns to HTML.
- An attribute ends at its closing bracket; brackets inside its string
  arguments, as in `#[Regex('/]/')]`, do not count.
- Keywords are matched case-insensitively.
