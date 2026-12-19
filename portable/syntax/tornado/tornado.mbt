///|
/// Tornado templates as a `Mode[State]`: `{{ }}`, `{% %}` and `{# #}` tags over
/// HTML.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
/// `{{!`, `{%!` and `{#!` are escaped delimiters, and
/// `{% comment ... %}` comments out the rest of its tag.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let inner = @template.curly("tornado", dialect, resolve~)
  @syntax.Mode::new("tornado", initial=State(inner.initial), tokenize_line=(
    line,
    state,
    sink,
  ) => State((inner.tokenize_line)(line, state.0, sink)))
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State(@template.Curly)

///|
let dialect : @template.Dialect = {
  keywords: [
    "and", "as", "assert", "autoescape", "block", "break", "class", "comment", "context",
    "continue", "datetime", "def", "del", "elif", "else", "end", "escape", "except",
    "exec", "extends", "finally", "for", "from", "global", "if", "import", "in",
    "include", "is", "json_encode", "lambda", "length", "linkify", "load", "module",
    "not", "or", "pass", "print", "put", "raise", "raw", "return", "self", "set",
    "squeeze", "super", "try", "url_escape", "while", "with", "without", "xhtml_escape",
    "yield",
  ],
  operators: ["and", "or", "not", "in", "is", "if", "else", "lambda", "for"],
  atoms: ["True", "False", "None"],
  atom_phrases: [],
  trim: "",
  blocks: [],
  line_syntax: false,
  escapes: true,
  comment_statements: ["comment"],
}
