///|
/// Twig templates as a `Mode[State]`: `{{ }}`, `{% %}` and `{# #}` tags over
/// HTML.
///
/// The text between tags is highlighted as `htmlmixed`, or `html` when
/// `resolve` has no `htmlmixed`, or left plain when it has neither; the
/// base language's own state lives in `State`, so equal states still mean
/// the rest of the document tokenizes the same way.
/// `-` and `~` control whitespace, and `{% verbatim %}` blocks are raw HTML.
pub fn mode(
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let inner = @template.curly("twig", dialect, resolve~)
  @syntax.Mode::new("twig", initial=State(inner.initial), tokenize_line=(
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
    "and", "as", "autoescape", "endautoescape", "block", "do", "endblock", "else",
    "elseif", "extends", "for", "endfor", "embed", "endembed", "filter", "endfilter",
    "flush", "from", "if", "endif", "in", "is", "include", "import", "not", "or",
    "set", "spaceless", "endspaceless", "with", "endwith", "trans", "endtrans", "blocktrans",
    "endblocktrans", "macro", "endmacro", "use", "verbatim", "endverbatim",
  ],
  operators: ["and", "or", "not", "in", "is", "matches", "starts", "ends"],
  atoms: [
    "true", "false", "null", "none", "empty", "defined", "divisibleby", "even", "odd",
    "iterable", "sameas",
  ],
  atom_phrases: [("same", "as"), ("divisible", "by")],
  trim: "-~",
  blocks: [
    { open: "verbatim", close: "endverbatim", comment: false, },
    { open: "raw", close: "endraw", comment: false, },
  ],
  line_syntax: false,
  escapes: false,
  comment_statements: [],
}
