# Gherkin

`gherkin` highlights Cucumber feature files as a `Mode[State]`, in every
dialect CodeMirror knows (`keywords.mbt` is its keyword table, regrouped by
kind and tried longest first). A line is a tag line, a comment, a keyword
line, a table row, a doc string delimiter, or free description text. The
state carries four things:

- the delimiter of an open doc string (`"""` or ```` ``` ````);
- whether a scenario or background is open, the only place a line can be
  a step: in a feature's description, `I want a refund` is text, though
  Croatian spells a step keyword `I `;
- whether the scenario is an outline, where `<name>` is a placeholder;
- whether the next table row heads an `Examples:` table.

Choices:

- `Feature:`, `Rule:`, `Scenario:` and the other section keywords are
  keywords, and the title after them is a heading. Step keywords
  (`Given`, `And`, `*`, ...) are keywords; step text is plain, with
  `"quoted"` arguments as strings and outline placeholders as variables.
- Tags (`@slow`) are meta: they annotate the next element, like an
  attribute. `# language: xx` is meta too; other `#` lines are comments.
- In tables `|` is punctuation, header cells are headings, and other cells
  are strings, with `\|`, `\\` and `\n` as escapes.
- Doc strings are strings; a content type after the opening delimiter is
  meta.

## Comparison with the CodeMirror mode (128 of 141 units agree)

| Old → new | Units | Why |
| --- | ---: | --- |
| gap → heading | 9 | The title after `Feature:` or `Scenario Outline:` is a heading |
| tag → meta | 4 | `@tag` is an annotation; `tag` is for markup |
