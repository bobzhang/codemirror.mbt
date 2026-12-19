# Factor

`mode()` is Factor as a `Mode[State]`; `tokenizer` is the same mode erased.
`languages` knows it as `factor`.

## State

`Code`, or one of the constructs that span lines: a `USING:` list
(`Vocabulary`), the slots of a `TUPLE:` (`Slots`, with the position inside
a `{ name class initial: value }` spec), a stack effect (`Stack`), a `"`
string (`Text`, which remembers the slot position to return to when the
string is a slot's initial value) and a `STRING:` block up to a line
holding only `;` (`StringBlock`). `!` comments end with their line inside
all of these, so a `;` or `)` in a comment does not close them. CodeMirror also had a `"""` string, which current
Factor does not.

## Within a line

Words are separated by whitespace.

- `USING:` lists vocabularies up to `;`, and `IN:` and `USE:` name one:
  meta.
- `:`, `::`, `MACRO:`, `MEMO:`, `GENERIC:`, `HOOK:` and the like declare a
  function, and a stack effect `( a b -- c )` may follow: `(`, `)` are
  punctuation, `--` an operator, the entries variables. `M:` takes a class
  (a type) and the generic word it implements (a declared function).
- `TUPLE:`, `ERROR:`, `SINGLETON:`, `MIXIN:`, `UNION:` and `PREDICATE:`
  declare a type; a tuple's slots are properties, with `{ name class
  initial: value }` typed in full. `SYMBOL:` and `CONSTANT:` declare
  constants.
- `x>>`, `>>x` and `x<<` are slot accessors: properties.
- `t`, `f`, `;`, `if`, `when`, `loop`, `inline` and other declaration words
  are keywords. `[ ] { }` and literal openers such as `H{` are
  punctuation; `+ - * / < > =` are operators. Any other word is a
  variable.
- `!` and `#!` start comments. Strings take `\` escapes; a word right
  before `"` is a string prefix (`SBUF"`), a keyword.
- `CHAR:` takes the next word as a character (a string), and `\` and
  `POSTPONE:` quote the next word (a function), whatever it spells:
  `CHAR: "` does not open a string.

## Comparison with the CodeMirror mode (58 of 107 units agree)

Every difference is intended:

| Old → new | Units | Why |
| --- | ---: | --- |
| tag → meta | 13 | Vocabulary names are meta, like MoonBit's `@pkg` |
| variable → keyword | 6 | `inline` is a declaration word |
| variable+declaration → type | 5 | The class of `M: point foo` is referenced, not defined |
| variable+declaration → type+declaration | 5 | `TUPLE: point` defines a class |
| type+builtin → property | 3 | `x>>` reads a slot |
| tag → function+declaration | 3 | The generic word of `M:` is being implemented |
| meta → variable | 2 | Stack-effect entries name stack values |
| string → escape | 2 | `\"` |
| keyword → operator | 2 | `*` and `+` |
| variable → property | 2 | Tuple slots |
| keyword → punctuation | 2 | `[` and `]` delimit a quotation |
| punctuation → operator | 2 | `--` separates inputs from outputs |
| variable+declaration → function+declaration | 2 | `: sq` defines a word |
