///|
/// Jinja2 templates as a `Mode[State]`: `{{ }}`, `{% %}` and `{# #}` tags over
/// HTML.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
/// `{%-` and `-%}` control whitespace, `{% raw %}` blocks are raw HTML, and
/// the line syntax is on: `#` and a space opening a line make a line
/// statement, and `##` starts a line comment.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let inner = @template.curly("jinja2", dialect, resolve~)
  @syntax.Mode::new("jinja2", initial=State(inner.initial), tokenize_line=(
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
    "and", "as", "block", "endblock", "by", "cycle", "debug", "else", "elif", "extends",
    "filter", "endfilter", "firstof", "do", "for", "endfor", "if", "endif", "ifchanged",
    "endifchanged", "ifequal", "endifequal", "ifnotequal", "set", "raw", "endraw",
    "endifnotequal", "in", "include", "load", "not", "now", "or", "parsed", "regroup",
    "reversed", "spaceless", "call", "endcall", "macro", "endmacro", "endspaceless",
    "ssi", "templatetag", "openblock", "closeblock", "openvariable", "closevariable",
    "without", "context", "openbrace", "closebrace", "opencomment", "closecomment",
    "widthratio", "url", "with", "endwith", "get_current_language", "trans", "endtrans",
    "noop", "blocktrans", "endblocktrans", "get_available_languages", "get_current_language_bidi",
    "pluralize", "autoescape", "endautoescape",
  ],
  operators: ["and", "or", "not", "in", "is", "if", "else"],
  atoms: ["true", "false", "none", "True", "False", "None"],
  atom_phrases: [],
  trim: "-+",
  blocks: [{ open: "raw", close: "endraw", comment: false, }],
  line_syntax: true,
  escapes: false,
  comment_statements: [],
}
