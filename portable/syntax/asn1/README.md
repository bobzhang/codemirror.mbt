# ASN.1

`mode()` is ASN.1 (X.680) as a `Mode[State]`, with the GDMO and SNMP SMI
words CodeMirror's mode knew. `tokenizer` is it erased. The registry names it
`asn1` and `asn.1`.

Reserved words are keywords, built-in types (`INTEGER`, `OCTET STRING`,
`Counter32`) are built-in types, and values (`TRUE`, `current`,
`read-only`) are built-in constants. Other names follow the standard's case
rule: a capitalized name is a type reference and a lowercase one a value.
The name before `::=` is a declaration, and the name before `DEFINITIONS` is
the module (meta). `::=` and `..` are operators, `...` is punctuation.

The state is where a line starts: in code, in a `"..."` string, or in a
`/* */` comment. A `--` comment ends at the next `--` or at the line end.

## Comparison with CodeMirror (149 of 251 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| variable+builtin+readonly → keyword | 26 | `OPTIONAL`, `DEFAULT` and the SNMP macros such as `OBJECT-TYPE` are keywords, not constants |
| type → keyword | 13 | `AUTOMATIC TAGS` and the other tagging words are keywords |
| punctuation → operator | 9 | `::=` is one operator |
| variable → meta+declaration | 8 | The module name before `DEFINITIONS` |
| comment → variable+builtin+readonly | 7 | SNMP `STATUS current` is a value; CodeMirror styled it `comment` |
| variable → type+declaration | 3 | The type assigned by `Rec ::=` |
| number → operator | 2 | `0..255` is two numbers and a range operator |
| string → variable, then everything → string (lines 14–16) | 1 + 33 | Inside a string `""` is a quote and a backslash is an ordinary character, as X.680 says. The sample's `"esc \" q"` therefore ends after `\"`, and its last `"` opens a string that runs to the end of the file. CodeMirror took `\"` as an escape |

The groups `variable → string`, `type → string`, `punctuation → string`,
`keyword → string` and `number → string` are all that last string.

ASN.1 also differs where the sample has no example: `/* */` comments,
`""` escapes, a `--` comment closed by `--` on the same line, `&Field` and
`@field` references, and the newer built-in types (`DATE`, `TIME`, `OID-IRI`).
