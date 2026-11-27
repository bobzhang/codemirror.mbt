// MoonBit mode: a simple-mode state machine (not a port; upstream has no
// MoonBit mode).
//
// States:
// - "start": code.
// - "string": inside "...", b"..." (pushed, so it nests in interpolations).
// - "interp": inside \{ ... } of a string; the closing brace pops.
// - "brace": a nested { ... } inside an interpolation.
// - "line_string": the rest of a $| line (interpolated multiline string).

///|
let keywords : String = "as|async|break|catch|const|continue|declare|defer|derive|else|enum|enumview|extern|fn|fnalias|for|guard|if|impl|in|is|let|letrec|lexmatch|loop|match|mut|noraise|nobreak|priv|pub|raise|readonly|return|struct|suberror|test|trait|traitalias|try|type|typealias|using|where|while|with"

///|
let builtin_types : String = "Int|Int8|Int16|Int64|UInt|UInt8|UInt16|UInt64|Byte|Bool|Char|Double|Float|String|StringView|Bytes|BytesView|Unit|Array|ArrayView|FixedArray|ReadOnlyArray|Map|Set|Option|Result|Ref|Iter|Iter2|Json|BigInt|Error|Self"

///|
let ident : String = "[a-zA-Z_][a-zA-Z0-9_]*"

///|
/// Rules shared by code and interpolations (everything but brackets, which
/// differ per state).
fn code_rules() -> Array[@simple.Rule] {
  [
    // Comments, including `///|` block separators and doc comments.
    @simple.rule(regex="\\/\\/.*", token=Style("comment")),
    // Multiline strings: #| is raw, $| interpolates.
    @simple.rule(regex="#\\|.*", token=Style("string")),
    @simple.rule(regex="\\$\\|", token=Style("string"), push="line_string"),
    // Attributes: #deprecated, #warnings(...), #cfg(...).
    @simple.rule(regex="#[a-zA-Z_][\\w.]*", token=Style("meta")),
    @simple.rule(regex="b?\"", token=Style("string"), push="string"),
    @simple.rule(
      regex="b?'(?:[^'\\\\]|\\\\(?:[ntrb'\"\\\\0]|x[0-9a-fA-F]{2}|o[0-7]{3}|u\\{[0-9a-fA-F]+\\}|u[0-9a-fA-F]{4}))'",
      token=Style("string-2"),
    ),
    @simple.rule(
      regex="(?:0[xX][0-9a-fA-F_]+|0[oO][0-7_]+|0[bB][01_]+|[0-9][0-9_]*(?:\\.(?!\\.)[0-9_]*)?(?:[eE][+-]?[0-9_]+)?)(?:UL|U|L|N|F)?",
      token=Style("number"),
    ),
    // Definitions: fn name, fn[T] name, fn Type::name.
    @simple.rule(
      regex="(fn)(\\[[^\\]]*\\])?(\\s+)([A-Z]\\w*::)?(" + ident + ")",
      token=Styles([
        Some("keyword"),
        None,
        None,
        Some("variable-3"),
        Some("def"),
      ]),
    ),
    @simple.rule(
      regex="(let)(\\s+)(mut\\s+)?(" + ident + ")",
      token=Styles([Some("keyword"), None, Some("keyword"), Some("def")]),
    ),
    @simple.rule(
      regex="(struct|enum|trait|type|suberror|typealias|traitalias)(\\s+)([A-Z]\\w*)",
      token=Styles([Some("keyword"), None, Some("def")]),
    ),
    @simple.rule(regex="(?:" + keywords + ")\\b", token=Style("keyword")),
    @simple.rule(
      regex="(?:true|false|Some|None|Ok|Err|self)\\b",
      token=Style("builtin"),
    ),
    @simple.rule(regex="(?:" + builtin_types + ")\\b", token=Style("atom")),
    // Package qualifiers: @json.parse, @moonbitlang/core/json.
    @simple.rule(regex="@[a-zA-Z_][\\w/]*", token=Style("meta")),
    // Labelled and optional arguments: name~, name?.
    @simple.rule(regex=ident + "[~?](?![=?])", token=Style("attribute")),
    @simple.rule(regex="[A-Z]\\w*", token=Style("variable-3")),
    @simple.rule(regex=ident, token=Style("variable")),
    @simple.rule(
      regex="\\.\\.[<=]?|=>|->|\\|>|[-+*\\/%=<>!&|^]+",
      token=Style("operator"),
    ),
  ]
}

///|
fn with_rules(
  first : Array[@simple.Rule],
  rest : Array[@simple.Rule],
) -> Array[@simple.Rule] {
  let out = first.copy()
  out.append(rest)
  out
}

///|
let moonbit_states : Array[(String, Array[@simple.Rule])] = [
  (
    "start",
    with_rules(code_rules(), [
      @simple.rule(regex="[\\{\\[\\(]", indent=true),
      @simple.rule(regex="[\\}\\]\\)]", dedent=true),
    ]),
  ),
  (
    "string",
    [
      // Strings end at the line end; recover on the next line.
      @simple.rule(regex="", sol=true, pop=true),
      @simple.rule(regex="\"", token=Style("string"), pop=true),
      @simple.rule(regex="\\\\\\{", token=Style("string-2"), push="interp"),
      @simple.rule(regex="\\\\.?", token=Style("string-2")),
      @simple.rule(regex="[^\"\\\\]+", token=Style("string")),
    ],
  ),
  (
    "line_string",
    [
      @simple.rule(regex="", sol=true, pop=true),
      @simple.rule(regex="\\\\\\{", token=Style("string-2"), push="interp"),
      @simple.rule(regex="(?:[^\\\\]|\\\\(?!\\{))+", token=Style("string")),
    ],
  ),
  (
    "interp",
    with_rules(
      [
        @simple.rule(regex="\\}", token=Style("string-2"), pop=true),
        @simple.rule(regex="\\{", push="brace"),
      ],
      code_rules(),
    ),
  ),
  (
    "brace",
    with_rules(
      [
        @simple.rule(regex="\\}", pop=true),
        @simple.rule(regex="\\{", push="brace"),
      ],
      code_rules(),
    ),
  ),
]

///|
let moonbit_meta : @simple.Meta = @simple.Meta::new(
  dont_indent_states=["string", "line_string"],
  electric_input=@js.RegExp::new("^\\s*[\\}\\]\\)]$"),
  line_comment="//",
  props={
    "fold": Json::string("brace"),
    "closeBrackets": { "pairs": "()[]{}\"\"" },
  },
)

///|
pub fn register() -> Unit {
  @simple.define_simple_mode("moonbit", moonbit_states, meta=moonbit_meta)
  @mode.define_mime("text/x-moonbit", @mode.ModeSpec::new("moonbit"))
}

///|
fn init {
  register()
}
