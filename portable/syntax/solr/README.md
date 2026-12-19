# Solr

`solr` highlights Solr (Lucene) query syntax as a `Mode[State]`. A quoted
phrase may span lines, so the state is whether one is open.

- `field:` is a property and its `:` is punctuation; `*:*` is the
  match-all operator.
- Bare terms and quoted phrases are strings, numeric terms are numbers,
  and `\x` escapes are escapes, in terms and phrases alike. Wildcards stay
  part of their term; a lone `*` (as in `[* TO 10]`) is an operator.
- `AND`, `OR`, `NOT` and `TO`, which Lucene recognizes only in uppercase,
  are operators, as are `&&`, `||`, `!`, the `+` and `-` prefixes, and the
  `~` and `^` of fuzziness and boosts.
- `/.../` is a regular expression, and range and group brackets are
  punctuation.

## Comparison with the CodeMirror mode (70 of 78 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → punctuation | 6 | The `:` after a field and range brackets are typed |
| deleted → operator | 1 | The `-` prefix is an operator; CodeMirror's `operator negative` maps to deleted, which outranks operator |
| inserted → operator | 1 | The `+` prefix, likewise for `operator positive` |

CodeMirror treated `and`, `or`, `not` and `to` as operators in any case;
Lucene does not, and neither does this mode.
