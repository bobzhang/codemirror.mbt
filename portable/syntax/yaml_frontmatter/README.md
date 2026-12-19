# YAML front matter

`mode(base~, resolve~)` is CodeMirror's `yaml-frontmatter`: a document in
the language `base` names (GFM by default) that may open with a YAML
header. The header starts when the first line with text begins with
`---`, and ends with the next line that begins with `---` or `...`; YAML
highlights both lines and those between. Blank lines before the first
text go to the body. The mode reads one line ahead, as Markdown does.

## Comparison with CodeMirror (22 of 55 units agree)

Every difference is the vocabulary of the `yaml` and `markdown` packages:
keys are properties and plain values strings, `:`, `[`, `,` and `]` are
punctuation, the `---` markers are meta, and code spans are strings.
