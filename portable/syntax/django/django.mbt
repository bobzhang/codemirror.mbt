///|
/// Django templates as a `Mode[State]`: `{{ }}`, `{% %}` and `{# #}` tags over
/// HTML.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
/// `{% comment %}` blocks are comments and `{% verbatim %}` blocks are raw
/// HTML.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let inner = @template.curly("django", dialect, resolve~)
  @syntax.Mode::new("django", initial=State(inner.initial), tokenize_line=(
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
    "in", "not", "or", "and", "block", "endblock", "for", "endfor", "true", "false",
    "filter", "endfilter", "loop", "none", "self", "super", "if", "elif", "endif",
    "as", "else", "import", "with", "endwith", "without", "context", "ifequal", "endifequal",
    "ifnotequal", "endifnotequal", "extends", "include", "load", "comment", "endcomment",
    "empty", "url", "static", "trans", "blocktrans", "endblocktrans", "now", "regroup",
    "lorem", "ifchanged", "endifchanged", "firstof", "debug", "cycle", "csrf_token",
    "autoescape", "endautoescape", "spaceless", "endspaceless", "ssi", "templatetag",
    "verbatim", "endverbatim", "widthratio",
  ],
  operators: ["and", "or", "not", "in", "is"],
  atoms: ["True", "False", "None"],
  trim: "",
  blocks: [
    { open: "comment", close: "endcomment", comment: true, },
    { open: "verbatim", close: "endverbatim", comment: false, },
  ],
  line_syntax: false,
  escapes: false,
  comment_statements: [],
}
