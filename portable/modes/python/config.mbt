///|
let common_keywords : Array[String] = [
  "as", "assert", "break", "class", "continue", "def", "del", "elif", "else", "except",
  "finally", "for", "from", "global", "if", "import", "lambda", "pass", "raise",
  "return", "try", "while", "with", "yield", "in", "False", "True",
]

///|
let common_builtins : Array[String] = [
  "abs", "all", "any", "bin", "bool", "bytearray", "callable", "chr", "classmethod",
  "compile", "complex", "delattr", "dict", "dir", "divmod", "enumerate", "eval",
  "filter", "float", "format", "frozenset", "getattr", "globals", "hasattr", "hash",
  "help", "hex", "id", "input", "int", "isinstance", "issubclass", "iter", "len",
  "list", "locals", "map", "max", "memoryview", "min", "next", "object", "oct", "open",
  "ord", "pow", "property", "range", "repr", "reversed", "round", "set", "setattr",
  "slice", "sorted", "staticmethod", "str", "sum", "super", "tuple", "type", "vars",
  "zip", "__import__", "NotImplemented", "Ellipsis", "__debug__",
]

///|
/// Keywords and builtins (used for completion).
pub fn hint_words() -> Array[String] {
  [..common_keywords, ..common_builtins, "exec", "print"]
}

///|
pub(all) enum Dialect {
  Python2
  Python3
  Cython
}

///|
priv struct Config {
  indent_unit : Int32
  hanging_indent : Int32
  py3 : Bool
  single_line_string_errors : Bool
  operators : Array[Matcher]
  delimiters : Matcher
  identifiers : Matcher
  keywords : Matcher
  builtins : Matcher
}

///|
let cython_keywords : Array[String] = [
  "by", "cdef", "cimport", "cpdef", "ctypedef", "enum", "except", "extern", "gil",
  "include", "nogil", "property", "public", "readonly", "struct", "union", "DEF",
  "IF", "ELIF", "ELSE",
]

///|
fn keyword_list(py3 : Bool, extra : Array[String]) -> Array[String] {
  if py3 {
    [
      ..common_keywords, ..extra, "nonlocal", "None", "aiter", "anext", "async",
      "await", "breakpoint", "match", "case",
    ]
  } else {
    [..common_keywords, ..extra, "exec", "print"]
  }
}

///|
fn builtin_list(py3 : Bool, extra : Array[String]) -> Array[String] {
  if py3 {
    [..common_builtins, ..extra, "ascii", "bytes", "exec", "print"]
  } else {
    [
      ..common_builtins, ..extra, "apply", "basestring", "buffer", "cmp", "coerce",
      "execfile", "file", "intern", "long", "raw_input", "reduce", "reload", "unichr",
      "unicode", "xrange", "None",
    ]
  }
}

///|
fn vocabulary(words : Array[String]) -> Matcher {
  let table = Set::from_array(words)
  let longest = words.iter().fold(init=0, (n, word) => n.max(word.length()))
  (line, pos) => {
    guard line.get(pos) is Some(c) && @lexer.ascii_word(c) else { return None }
    let mut end = pos + 1
    while line.get(end) is Some(next) && @lexer.ascii_word(next) {
      guard end - pos < longest else { return None }
      end += 1
    }
    if table.contains(line[pos:end].to_owned()) {
      Some(end - pos)
    } else {
      None
    }
  }
}

///|
let py2_keywords : Matcher = vocabulary(keyword_list(false, []))

///|
let py3_keywords : Matcher = vocabulary(keyword_list(true, []))

///|
let cython_words : Matcher = vocabulary(keyword_list(true, cython_keywords))

///|
let py2_builtins : Matcher = vocabulary(builtin_list(false, []))

///|
let py3_builtins : Matcher = vocabulary(builtin_list(true, []))

///|
let word_operators : Matcher = vocabulary(["and", "or", "not", "is"])

///|
let self_names : Matcher = vocabulary(["self", "cls"])

///|
fn identifier(line : String, pos : Int32, py3 : Bool) -> Int32? {
  guard line.get(pos) is Some(c) &&
    (c is ('_' | 'a'..<='z' | 'A'..<='Z') || (py3 && c >= 0xa1)) else {
    return None
  }
  Some(
    @lexer.take_while(line, pos + 1, u => {
      @lexer.ascii_word(u) || (py3 && u >= 0xa1)
    }) -
    pos,
  )
}

///|
fn delimiter(line : String, pos : Int32) -> Int32? {
  if line.get(pos) is Some(c) && "()[]{}@,:`=;.\\".contains_code_unit(c) {
    Some(1)
  } else {
    None
  }
}

///|
fn operator_length(line : String, pos : Int32) -> Int32? {
  match line.get(pos) {
    Some('+' | '-' | '*' | '/' | '%' | '&' | '|' | '^') =>
      Some(if line.get(pos + 1) == Some('=') { 2 } else { 1 })
    Some('<' | '>' | '=') =>
      Some(@lexer.take_while(line, pos + 1, c => c is ('<' | '>' | '=')) - pos)
    Some('!') if line.get(pos + 1) == Some('=') => Some(2)
    Some('~' | '!' | '@') => Some(1)
    Some('.') if line.get(pos + 1) == Some('.') &&
      line.get(pos + 2) == Some('.') => Some(3)
    _ => None
  }
}

///|
fn Config::standard(
  dialect : Dialect,
  indent_unit : Int32,
  hanging_indent : Int32,
  string_errors : Bool,
) -> Config {
  let py3 = !(dialect is Python2)
  {
    indent_unit,
    hanging_indent,
    py3,
    single_line_string_errors: string_errors,
    operators: [operator_length],
    delimiters: delimiter,
    identifiers: (line, pos) => identifier(line, pos, py3),
    keywords: match dialect {
      Python2 => py2_keywords
      Python3 => py3_keywords
      Cython => cython_words
    },
    builtins: if py3 {
      py3_builtins
    } else {
      py2_builtins
    },
  }
}

///|
/// Additional keywords in the Cython dialect.
pub fn cython_extra_words() -> Iter[String] {
  cython_keywords.iter()
}

///|
/// Prepare editor documents with the host’s UTF-16 matchers. The Cython MIME
/// supplies its additional keywords through the same option as CodeMirror.
/// Extra operators run before the ordinary operator rule. Word patterns receive
/// the full keyword or builtin list if it contains non-identifier entries.
pub fn editor_factory(
  py3~ : Bool,
  indent_unit~ : Int32,
  hanging_indent~ : Int32,
  single_line_string_errors~ : Bool,
  leading_operators~ : Array[Matcher],
  operator? : Matcher,
  delimiters? : Matcher,
  identifiers? : Matcher,
  extra_keywords~ : Array[String],
  extra_builtins~ : Array[String],
  word_pattern~ : (Array[String]) -> Matcher,
) -> (Int32) -> EditorState {
  let base = Config::standard(
    if py3 {
      Python3
    } else {
      Python2
    },
    indent_unit,
    hanging_indent,
    single_line_string_errors,
  )
  fn matcher(words : Array[String]) -> Matcher {
    if words.all(w => {
        !w.is_empty() &&
        @lexer.take_while(w, 0, @lexer.ascii_word) == w.length()
      }) {
      vocabulary(words)
    } else {
      word_pattern(words)
    }
  }
  let conf = {
    ..base,
    operators: [..leading_operators, operator.unwrap_or(operator_length)],
    delimiters: delimiters.unwrap_or(base.delimiters),
    identifiers: identifiers.unwrap_or(base.identifiers),
    keywords: if extra_keywords.is_empty() {
      base.keywords
    } else {
      matcher(keyword_list(base.py3, extra_keywords))
    },
    builtins: if extra_builtins.is_empty() {
      base.builtins
    } else {
      matcher(builtin_list(base.py3, extra_builtins))
    },
  }
  base => { parser: State::from_config(conf, base), }
}
