# reStructuredText

reStructuredText as a `Mode[State]` with one line of lookahead. A section
title is known only from the adornment under it, which the mode reads
through the lookahead, as Markdown does for setext headings. The state is
the block a line continues: a literal block (and the paragraph's column),
a comment, a directive body (its column, the body's first column, and the
embedded language and its state), or a doctest block.

- Titles and adornment lines (one punctuation character, four or more
  times) are `heading`.
- Explicit markup: `.. ` is `meta`; a directive name `keyword` and its
  `::` `meta`; a target's name and URL `link`; a footnote or citation
  label `link`; a substitution `|name|` `variable`; a comment `comment`,
  over its indented lines.
- The bodies of `code`, `code-block` and `sourcecode` embed the language
  their argument names, through `resolve`. The lines the language reads
  ahead lose the block's indentation too, as its own lines do. They are strings while the
  language has no native mode, as Python has none yet; `@languages`
  resolves them, so they highlight once it lands. Options (`:linenos:`)
  before the content are `attribute`.
- `.. math::` bodies and the `:math:` role, before or after the text, are
  TeX math, embedded from
  `syntax/stex`.
- `>>>` and `...` prompts are `meta`, and the code after them is Python
  through `resolve`, a string until then. Output lines are plain.
- A paragraph ending in `::` styles the `::` as `meta` and makes the next
  indented block a literal block, a `string`.
- Inline markup, read within one line: `**strong**`, `*emphasis*`,
  ``` ``literal`` ``` (`string`), roles (`:name:` `meta`/`keyword`/`meta`,
  text `string`), `` `text`_ ``, `name_` and `[1]_` references (`link`),
  `|substitutions|` (`variable`), bare URIs (`link`), and backslash
  escapes. Inline markup does not continue onto the next line.
- Bullet and enumerated list markers are `punctuation`.

## Comparison with the CodeMirror mode (343 of 443 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| quote → link | 34 | Footnote and citation labels and references are links, not quotes |
| meta → string | 12 | A literal block is code text, as in Markdown |
| gap → string | 10 | Code-block and doctest Python is a string until Python has a native mode |
| keyword → string | 10 | The same: CodeMirror highlighted the Python |
| gap → meta | 5 | The `::` that introduces a literal block, and the `>>>` prompt |
| gap → heading | 5 | The title above its underline, read through the lookahead |
| operator → meta | 3 | An indented `>>>` prompt is a prompt, not Python's operator |
| gap → operator | 3 | `^` and `+` in TeX math |
| variable → string | 3 | Python, as above |
| variable+declaration → string | 3 | Python, as above |
| deleted → gap | 2 | `-7` in prose is not a deletion: CodeMirror's overlay styled signed numbers |
| keyword → gap | 2 | Numbers in prose are plain (`null number` mapped to keyword) |
| gap → variable | 2 | Letters in `:math:` are math variables |
| inserted → gap | 2 | `+3` in prose is not an insertion |
| link → gap | 1 | A URI does not take the sentence's final `.` |
| number → string | 1 | Python, as above |
| keyword → number | 1 | A digit in `:math:` is a number |
| operator → string | 1 | Python, as above |

The mode also differs where the sample has no example: list markers are
punctuation, and a title's inline markup is part of the heading.
