// GENERATED from mode/livescript/livescript.js. Do not edit.

///|
/// The rule sets: name, then (token, regexp source, next state) per rule.
let rule_specs : Array[(String, Array[(String, String, String?)])] = [
  (
    "start",
    [
      ("comment.doc", "^\\/\\*", Some("comment")),
      ("comment", "^#.*", None),
      (
        "keyword",
        "^(?:t(?:h(?:is|row|en)|ry|ypeof!?)|c(?:on(?:tinue|st)|a(?:se|tch)|lass)|i(?:n(?:stanceof)?|mp(?:ort(?:\\s+all)?|lements)|[fs])|d(?:e(?:fault|lete|bugger)|o)|f(?:or(?:\\s+own)?|inally|unction)|s(?:uper|witch)|e(?:lse|x(?:tends|port)|val)|a(?:nd|rguments)|n(?:ew|ot)|un(?:less|til)|w(?:hile|ith)|o[fr]|return|break|let|var|loop)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "constant.language",
        "^(?:true|false|yes|no|on|off|null|void|undefined)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "invalid.illegal",
        "^(?:p(?:ackage|r(?:ivate|otected)|ublic)|i(?:mplements|nterface)|enum|static|yield)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "language.support.class",
        "^(?:R(?:e(?:gExp|ferenceError)|angeError)|S(?:tring|yntaxError)|E(?:rror|valError)|Array|Boolean|Date|Function|Number|Object|TypeError|URIError)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "language.support.function",
        "^(?:is(?:NaN|Finite)|parse(?:Int|Float)|Math|JSON|(?:en|de)codeURI(?:Component)?)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "variable.language",
        "^(?:t(?:hat|il|o)|f(?:rom|allthrough)|it|by|e)(?![$\\w]|-[A-Za-z]|\\s*:(?![:=]))",
        None,
      ),
      (
        "identifier",
        "^(?![\\d\\s])[$\\w\\xAA-\\uFFDC](?:(?!\\s)[$\\w\\xAA-\\uFFDC]|-[A-Za-z])*\\s*:(?![:=])",
        None,
      ),
      (
        "variable",
        "^(?![\\d\\s])[$\\w\\xAA-\\uFFDC](?:(?!\\s)[$\\w\\xAA-\\uFFDC]|-[A-Za-z])*",
        None,
      ),
      ("keyword.operator", "^(?:\\.{3}|\\s+\\?)", None),
      ("keyword.variable", "^(?:@+|::|\\.\\.)", Some("key")),
      ("keyword.operator", "^\\.\\s*", Some("key")),
      ("string", "^\\\\\\S[^\\s,;)}\\]]*", None),
      ("string.doc", "^'''", Some("qdoc")),
      ("string.doc", "^\"\"\"", Some("qqdoc")),
      ("string", "^'", Some("qstring")),
      ("string", "^\"", Some("qqstring")),
      ("string", "^`", Some("js")),
      ("string", "^<\\[", Some("words")),
      ("string.regex", "^\\/\\/", Some("heregex")),
      (
        "string.regex",
        "^\\/(?:[^[\\/\\n\\\\]*(?:(?:\\\\.|\\[[^\\]\\n\\\\]*(?:\\\\.[^\\]\\n\\\\]*)*\\])[^[\\/\\n\\\\]*)*)\\/[gimy$]{0,4}",
        Some("key"),
      ),
      (
        "constant.numeric",
        "^(?:0x[\\da-fA-F][\\da-fA-F_]*|(?:[2-9]|[12]\\d|3[0-6])r[\\da-zA-Z][\\da-zA-Z_]*|(?:\\d[\\d_]*(?:\\.\\d[\\d_]*)?|\\.\\d[\\d_]*)(?:e[+-]?\\d[\\d_]*)?[\\w$]*)",
        None,
      ),
      ("lparen", "^[({[]", None),
      ("rparen", "^[)}\\]]", Some("key")),
      ("keyword.operator", "^\\S+", None),
      ("text", "^\\s+", None),
    ],
  ),
  (
    "heregex",
    [
      ("string.regex", "^.*?\\/\\/[gimy$?]{0,4}", Some("start")),
      ("string.regex", "^\\s*#{", None),
      ("comment.regex", "^\\s+(?:#.*)?", None),
      ("string.regex", "^\\S+", None),
    ],
  ),
  (
    "key",
    [
      ("keyword.operator", "^[.?@!]+", None),
      (
        "identifier",
        "^(?![\\d\\s])[$\\w\\xAA-\\uFFDC](?:(?!\\s)[$\\w\\xAA-\\uFFDC]|-[A-Za-z])*",
        Some("start"),
      ),
      ("text", "^", Some("start")),
    ],
  ),
  (
    "comment",
    [("comment.doc", "^.*?\\*\\/", Some("start")), ("comment.doc", "^.+", None)],
  ),
  ("qdoc", [("string", "^.*?'''", Some("key")), ("string", "^.+", None)]),
  ("qqdoc", [("string", "^.*?\"\"\"", Some("key")), ("string", "^.+", None)]),
  (
    "qstring",
    [
      ("string", "^[^\\\\']*(?:\\\\.[^\\\\']*)*'", Some("key")),
      ("string", "^.+", None),
    ],
  ),
  (
    "qqstring",
    [
      ("string", "^[^\\\\\"]*(?:\\\\.[^\\\\\"]*)*\"", Some("key")),
      ("string", "^.+", None),
    ],
  ),
  (
    "js",
    [
      ("string", "^[^\\\\`]*(?:\\\\.[^\\\\`]*)*`", Some("key")),
      ("string", "^.+", None),
    ],
  ),
  ("words", [("string", "^.*?\\]>", Some("key")), ("string", "^.+", None)]),
]

///|
let indenter_src : String = "(?:[({[=:]|[-~]>|\\b(?:e(?:lse|xport)|d(?:o|efault)|t(?:ry|hen)|finally|import(?:\\s*all)?|const|var|let|new|catch(?:\\s*(?![\\d\\s])[$\\w\\xAA-\\uFFDC](?:(?!\\s)[$\\w\\xAA-\\uFFDC]|-[A-Za-z])*)?))\\s*$"
