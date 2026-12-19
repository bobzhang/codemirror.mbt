///|
/// XQuery's keywords, from CodeMirror's list. XQuery reserves none of them:
/// the mode reads them as keywords except where a name must stand.
fn is_keyword(word : StringView) -> Bool {
  keywords.contains(word)
}

///|
let keywords : @syntax.WordSet = @syntax.WordSet::new([
  "after", "all", "allowing", "ancestor", "ancestor-or-self", "any", "array", "as",
  "ascending", "at", "attribute", "base-uri", "before", "boundary-space", "by", "case",
  "cast", "castable", "catch", "child", "collation", "comment", "construction", "contains",
  "content", "context", "copy", "copy-namespaces", "count", "decimal-format", "declare",
  "default", "delete", "descendant", "descendant-or-self", "descending", "diacritics",
  "different", "distance", "document", "document-node", "element", "else", "empty",
  "empty-sequence", "encoding", "end", "entire", "every", "exactly", "except", "external",
  "first", "following", "following-sibling", "for", "from", "ftand", "ftnot", "ft-option",
  "ftor", "function", "fuzzy", "greatest", "group", "if", "import", "in", "inherit",
  "insensitive", "insert", "instance", "intersect", "into", "invoke", "is", "item",
  "language", "last", "lax", "least", "let", "levels", "lowercase", "map", "modify",
  "module", "most", "namespace", "next", "no", "node", "nodes", "no-inherit", "no-preserve",
  "not", "occurs", "of", "only", "option", "order", "ordered", "ordering", "paragraph",
  "paragraphs", "parent", "phrase", "preceding", "preceding-sibling", "preserve",
  "previous", "processing-instruction", "relationship", "rename", "replace", "return",
  "revalidation", "same", "satisfies", "schema", "schema-attribute", "schema-element",
  "score", "self", "sensitive", "sentence", "sentences", "sequence", "skip", "sliding",
  "some", "stable", "start", "stemming", "stop", "strict", "strip", "switch", "text",
  "then", "thesaurus", "times", "to", "transform", "treat", "try", "tumbling", "type",
  "typeswitch", "union", "unordered", "update", "updating", "uppercase", "using",
  "validate", "value", "variable", "version", "weight", "when", "where", "wildcards",
  "window", "with", "without", "word", "words", "xquery", "eq", "ne", "lt", "le",
  "gt", "ge", "and", "or", "div", "idiv", "mod",
])
