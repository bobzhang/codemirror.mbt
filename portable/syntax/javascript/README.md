# JavaScript, TypeScript, JSON and JSON-LD

`mode(dialect~)` builds JavaScript (`JavaScript`), TypeScript
(`TypeScript`), JSON as JavaScript reads it (`Json`) or JSON-LD (`JsonLd`)
as a `Mode[State]`. `json()` builds strict JSON as a `Mode[Unit]`.
Registered names: `javascript` (`js`, `mjs`, `cjs`, `ecmascript`, `node`),
`typescript` (`ts`, `mts`, `cts`), `json` (`jsonl`, `ndjson`), strict;
`jsonc` (`json5`), with comments; `jsonld` (`json-ld`).

## Strict JSON

`json` follows RFC 8259, one line at a time:

- **Line-local:** a JSON string cannot span lines and there are no comments. An unterminated `"` or a stray `/*` colours its own line only. In JSON Lines, one bad record never colours the records after it.
- **Invalid:** anything JSON does not allow:
  - `//` and `/* */`;
  - bare words such as `bad` or `trueish`;
  - numbers such as `01`, `1.`, `.5` or `0x1`;
  - unknown escapes;
  - raw control characters in strings.
- **Tokens:**
  - a string followed by `:` on the same line is a property, and every other string is a string;
  - valid escapes are escapes;
  - a number, its `-` included, is a number;
  - `true`, `false` and `null` are atoms;
  - brackets, `,` and `:` are punctuation.
- **openseek:** `json_test.mbt` carries openseek's strict JSON lexer tests. They agree with openseek under the mapping Identifier → variable, Delimiter → punctuation, Constant → atom, with three deliberate differences:
  - a key is a property, not a string;
  - an escape is its own token;
  - a character JSON does not allow, such as `/` or `🌟`, is invalid, not punctuation.

`jsonc` and `json5` keep the JavaScript reading, with comments; it is also what the comparison below measures.

The state is a stack of open brackets, each saying what it holds: a block,
a class body, an enum body, an object literal, an object type, a
destructuring pattern, parameters, plain parentheses, an array, type
arguments, a template string or its `${}`. Three more fields carry over:

- what the previous token leaves next (a regular expression or a division,
  a key, a parameter list);
- the declaration in progress (`let` names, a function, class, interface,
  type or enum name, an import clause);
- whether the next tokens are a TypeScript type.

Block comments, template strings and strings continued by a backslash span
lines. A line that ends with an operand may end its statement, which stands
in for semicolon insertion. The next line's first token decides: an
operator, a closing bracket, `{`, `extends`, `implements`, `as` and the like
continue the declaration or type, and anything else ends it.

`run` is the same tokenizer from a given offset, stopping at a JSX
element's `<` or before the delimiter that ends an embedded expression.
`expression(until)` is the state for one, which starts where an operand
may: `run` stops before the first `}`, `)` or `:` (as `until` says) outside
the brackets, strings, template strings, regular expressions and comments
the expression opens, on any line, and a ternary's `:` does not count.
`hole` is `expression(Brace)`. `../jsx` builds on it for `{...}`, and
`../pug` for `#{...}`, mixin arguments and `when`. Inside an embedded
expression, unless `jsx` is set, a `(` does not look ahead on the line for
an arrow's `=>`: the rest of the line is the host's, and a bracket or `=>`
there would decide how the expression reads. Parenthesized arrow
parameters there are plain variables; `x => ...` still declares `x`.

| Construct | Tag |
| --- | --- |
| A name before `(` (or before `<T>(` in TypeScript) | `function` |
| The name after `function`, a method name | `function+declaration` |
| `let`, `const`, `var`, parameter, pattern, import and arrow parameter names | `variable+declaration` |
| Class, interface, type alias and enum names | `type+declaration` |
| Enum members | `variable+declaration+readonly` |
| Names after `.` and `?.`, object and class keys | `property` |
| Shorthand properties `{ a, b }` | `variable`: they read a variable |
| Names in TypeScript type positions | `type`; `number`, `string` and the other primitives add `builtin` |
| `true`, `false`, `null`, `undefined`, `NaN`, `Infinity` | `variable+builtin+readonly` |
| `/** */` comments | `comment+doc` |
| Regular expressions | `regexp` |
| Escapes in strings and templates | `escape` |
| Template text | `string`; `${` and `}` are `punctuation` |
| `@decorator` | `meta` |
| `...` | `operator` |
| JSON keys | `property`; JSON-LD keywords such as `"@id"` are `meta` |

## Comparison with CodeMirror

Every difference below is intended.

### JavaScript (5654 of 7535 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 806 | Brackets, `,`, `;`, `:` and `.` are typed |
| property → function | 590 | A method name before `(` is a call |
| variable → function | 289 | A name before `(` is a call, as in MoonBit |
| string → punctuation | 54 | A template's `${` and `}` delimit code, not text |
| string → regexp | 46 | Regular expressions have their own type; CodeMirror styled them `string-2` |
| variable+declaration → function+declaration | 42 | The name after `function` is a function |
| string → escape | 22 | `\n`, `\t` and the like are escapes |
| property → variable | 17 | Shorthand properties read a variable |
| meta → operator | 15 | Spread `...` is an operator |

### TypeScript (449 of 718 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 77 | As in JavaScript |
| type → type+builtin | 49 | `number`, `string`, `object`, `void` and the other primitives are built in |
| property → function+declaration | 23 | Method signatures and `constructor` define functions |
| variable+declaration → type+declaration | 20 | Interface, class and enum names are types |
| variable+declaration → variable+declaration+readonly | 12 | Enum members are constants |
| variable → keyword | 12 | `from` in `import type { … } from`, `is` in a type predicate, `module` in `declare module` |
| string → punctuation | 9 | As in JavaScript |
| string → regexp | 8 | As in JavaScript |
| variable → variable+declaration | 8 | `Readable` in `import type { Readable }` is bound by the import; CodeMirror lost track after `import type` |
| type → keyword | 7 | `asserts` in an assertion signature |
| property → function | 7 | As in JavaScript |
| variable → function | 6 | As in JavaScript |
| variable → type+builtin | 6 | `string` in `x is string` is a type |
| variable+declaration → function+declaration | 6 | As in JavaScript |
| property → keyword | 5 | `const` in `as const` |
| type → type+declaration | 5 | The name after `type` is defined there |
| variable+declaration → keyword | 4 | `type` in `import type` is a keyword, not a binding |
| variable → meta, operator → meta | 5 | A decorator `@memo` is one meta token |

### JSON (42 of 175 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| string → property | 81 | Keys are properties; CodeMirror styled them `string property`, which maps to string |
| gap → punctuation | 40 | Brackets, `:` and `,` |
| string → escape | 12 | Escapes in strings |

### JSON-LD (214 of 241 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 27 | Brackets, `:` and `,` |

CodeMirror also marked local variables (`variable-2`) apart from globals.
Both map to `variable`, so scope tracking has no visible effect and the
native mode does not track scopes.

## openseek's lexer cases

`openseek_cases_test.mbt` holds every case of openseek's JavaScript lexer
tests (`editor/syntax/lang_javascript/lexer_test.mbt`): 5 tests, three
token streams rendered as one `start-end tag text` line per token in
document offsets, and two checks of the state between lines.

openseek's tags map to ours as follows: `Keyword` → `keyword`;
`Identifier`, `Variable` → `variable`; `String` → `string`; `Number` →
`number`; `Comment` → `comment`; `CommentDoc` → `comment+doc`;
`Punctuation`, `Delimiter` → `punctuation`; `Operator` → `operator`;
`Type` → `type`; `Function` → `function`; `Constant` →
`variable+builtin+readonly` or `number`; `StringEscape` → `escape`;
`Regexp` → `regexp`; `Invalid` → `invalid`; `Plain` → no token. Declared
names add `declaration` here (`function start`, the parameter `name`,
`const greeting`, `var x`), which is finer, not a difference.

Every span and type agrees but these, all intended; no lexer fix was
needed:

| Source | openseek | Here | Why |
| --- | --- | --- | --- |
| `new Map(` | `Type` | `function` | A name before `(` is a call, capitalized or not |
| `${`, `}` in a template | `StringEscape` | `punctuation` | They delimit code, not text |
| `user.name` | `Identifier` `name` | `property` `name` | A name after `.` is a property |
| The state tests | `push_mode` and `physical_equal` on `TokenizerState` | equality of the states `tokenize_lines` returns | This API has neither; the checks are the same: inside a template after its first line, back to the start after the closing `` ` ``, unchanged across a plain line |
