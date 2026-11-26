// Python mode (port of mode/python/python.js).

///|
fn re(s : String, flags~ : String = "") -> @js.RegExp {
  @js.RegExp::new(s, flags~)
}

///|
fn word_regexp(words : Array[String]) -> @js.RegExp {
  re("^((" + words.join(")|(") + "))\\b")
}

///|
let word_operators : @js.RegExp = word_regexp(["and", "or", "not", "is"])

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
priv struct Conf {
  indent_unit : Int32
  delimiters : @js.RegExp
  operators : Array[@js.RegExp]
  hanging_indent : Int32
  py3 : Bool
  identifiers : @js.RegExp
  string_prefixes : @js.RegExp
  keywords : @js.RegExp
  builtins : @js.RegExp
  single_line_string_errors : Bool
}

///|
priv enum Tok {
  Base
  Str(String, Bool, Tok)
  FmtStr(String, Bool, Tok)
  Nested(Int32, Tok)
}

///|
priv struct Scope {
  offset : Int32
  ty : String
  align : Int32?
}

///|
priv struct PyState {
  conf : Conf
  mut tokenize : Tok
  scopes : Array[Scope]
  mut indent : Int32
  mut last_token : String?
  mut lambda : Bool
  mut dedent : Bool
  mut error_token : Bool
  mut beginning_of_line : Bool
}

///|
fn top(st : PyState) -> Scope {
  st.scopes[st.scopes.length() - 1]
}

///|
fn str_concat(style : String?, extra : String) -> String {
  style.unwrap_or("null") + extra
}

///|
fn token_base(stream : @mode.StringStream, st : PyState) -> String? {
  let sol = stream.sol() && st.last_token != Some("\\")
  if sol {
    st.indent = stream.indentation()
  }
  // Handle scope changes
  if sol && top(st).ty == "py" {
    let scope_offset = top(st).offset
    if stream.eat_space() {
      let line_offset = stream.indentation()
      if line_offset > scope_offset {
        push_py_scope(st)
      } else if line_offset < scope_offset &&
        dedent(stream, st) &&
        stream.peek() != Some("#") {
        st.error_token = true
      }
      return None
    } else {
      let style = token_base_inner(stream, st, false)
      if scope_offset > 0 && dedent(stream, st) {
        return Some(str_concat(style, " error"))
      }
      return style
    }
  }
  token_base_inner(stream, st, false)
}

///|
let comment_re : @js.RegExp = re("^#.*")

///|
let num_start_re : @js.RegExp = re("^[0-9\\.]")

///|
let float1_re : @js.RegExp = re("^[\\d_]*\\.\\d+(e[\\+\\-]?\\d+)?", flags="i")

///|
let float2_re : @js.RegExp = re("^[\\d_]+\\.\\d*")

///|
let float3_re : @js.RegExp = re("^\\.\\d+")

///|
let imag_re : @js.RegExp = re("J", flags="i")

///|
let hex_re : @js.RegExp = re("^0x[0-9a-f_]+", flags="i")

///|
let bin_re : @js.RegExp = re("^0b[01_]+", flags="i")

///|
let oct_re : @js.RegExp = re("^0o[0-7_]+", flags="i")

///|
let dec_re : @js.RegExp = re("^[1-9][\\d_]*(e[\\+\\-]?[\\d_]+)?")

///|
let zero_re : @js.RegExp = re("^0(?![\\dx])", flags="i")

///|
let long_re : @js.RegExp = re("L", flags="i")

///|
let self_re : @js.RegExp = re("^(self|cls)\\b")

///|
fn token_base_inner(
  stream : @mode.StringStream,
  st : PyState,
  in_format : Bool,
) -> String? {
  let conf = st.conf
  if stream.eat_space() {
    return None
  }
  // Handle Comments
  if !in_format && stream.matches(comment_re) {
    return Some("comment")
  }
  // Handle Number Literals
  if stream.matches(num_start_re, consume=false) {
    let mut float_literal = false
    // Floats
    if stream.matches(float1_re) {
      float_literal = true
    }
    if stream.matches(float2_re) {
      float_literal = true
    }
    if stream.matches(float3_re) {
      float_literal = true
    }
    if float_literal {
      // Float literals may be "imaginary"
      ignore(stream.eat_re(imag_re))
      return Some("number")
    }
    // Integers
    let mut int_literal = false
    if stream.matches(hex_re) {
      int_literal = true
    }
    if stream.matches(bin_re) {
      int_literal = true
    }
    if stream.matches(oct_re) {
      int_literal = true
    }
    if stream.matches(dec_re) {
      // Decimal literals may be "imaginary"
      ignore(stream.eat_re(imag_re))
      int_literal = true
    }
    // Zero by itself with no other piece of number.
    if stream.matches(zero_re) {
      int_literal = true
    }
    if int_literal {
      // Integer literals may be "long"
      ignore(stream.eat_re(long_re))
      return Some("number")
    }
  }
  // Handle Strings
  if stream.matches(conf.string_prefixes) {
    let cur = stream.current()
    let is_fmt = @js.str_index_of(@js.to_lower(cur), "f", 0) != -1
    st.tokenize = string_factory(cur, st.tokenize, is_fmt)
    return run_tokenizer(stream, st)
  }
  for op in conf.operators {
    if stream.matches(op) {
      return Some("operator")
    }
  }
  if stream.matches(conf.delimiters) {
    return Some("punctuation")
  }
  if st.last_token == Some(".") && stream.matches(conf.identifiers) {
    return Some("property")
  }
  if stream.matches(conf.keywords) || stream.matches(word_operators) {
    return Some("keyword")
  }
  if stream.matches(conf.builtins) {
    return Some("builtin")
  }
  if stream.matches(self_re) {
    return Some("variable-2")
  }
  if stream.matches(conf.identifiers) {
    if st.last_token == Some("def") || st.last_token == Some("class") {
      return Some("def")
    }
    return Some("variable")
  }
  // Handle non-detected items
  ignore(stream.next())
  if in_format {
    None
  } else {
    Some("error")
  }
}

///|
fn string_factory(delimiter : String, outer : Tok, fmt : Bool) -> Tok {
  let mut delimiter = delimiter
  while @js.str_index_of("rubf", @js.to_lower(@js.str_char_at(delimiter, 0)), 0) >=
        0 &&
        delimiter.length() > 0 {
    delimiter = @js.str_slice(delimiter, 1, delimiter.length())
  }
  let single = delimiter.length() == 1
  if fmt {
    FmtStr(delimiter, single, outer)
  } else {
    Str(delimiter, single, outer)
  }
}

///|
let fmt_body_re : @js.RegExp = re("[^'\"\\{\\}\\\\]")

///|
let str_body_re : @js.RegExp = re("[^'\"\\\\]")

///|
let quote_re : @js.RegExp = re("['\"]")

///|
fn token_fmt_string(
  delimiter : String,
  single : Bool,
  outer : Tok,
  stream : @mode.StringStream,
  st : PyState,
) -> String? {
  let self_tok = st.tokenize
  while !stream.eol() {
    ignore(stream.eat_while_re(fmt_body_re))
    if stream.eat("\\") is Some(_) {
      ignore(stream.next())
      if single && stream.eol() {
        return Some("string")
      }
    } else if stream.match_str(delimiter) {
      st.tokenize = outer
      return Some("string")
    } else if stream.match_str("{{") {
      // ignore {{ in f-str
      return Some("string")
    } else if stream.match_str("{", consume=false) {
      // switch to nested mode
      st.tokenize = Nested(0, self_tok)
      if stream.current() != "" {
        return Some("string")
      } else {
        return run_tokenizer(stream, st)
      }
    } else if stream.match_str("}}") {
      return Some("string")
    } else if stream.match_str("}") {
      // single } in f-string is an error
      return Some("error")
    } else {
      ignore(stream.eat_re(quote_re))
    }
  }
  if single {
    if st.conf.single_line_string_errors {
      return Some("error")
    } else {
      st.tokenize = outer
    }
  }
  Some("string")
}

///|
fn token_string(
  delimiter : String,
  single : Bool,
  outer : Tok,
  stream : @mode.StringStream,
  st : PyState,
) -> String? {
  while !stream.eol() {
    ignore(stream.eat_while_re(str_body_re))
    if stream.eat("\\") is Some(_) {
      ignore(stream.next())
      if single && stream.eol() {
        return Some("string")
      }
    } else if stream.match_str(delimiter) {
      st.tokenize = outer
      return Some("string")
    } else {
      ignore(stream.eat_re(quote_re))
    }
  }
  if single {
    if st.conf.single_line_string_errors {
      return Some("error")
    } else {
      st.tokenize = outer
    }
  }
  Some("string")
}

///|
fn token_nested(
  depth : Int32,
  str_tok : Tok,
  stream : @mode.StringStream,
  st : PyState,
) -> String? {
  let inner = token_base_inner(stream, st, true)
  if inner == Some("punctuation") {
    if stream.current() == "{" {
      st.tokenize = Nested(depth + 1, str_tok)
    } else if stream.current() == "}" {
      st.tokenize = if depth > 1 { Nested(depth - 1, str_tok) } else { str_tok }
    }
  }
  inner
}

///|
fn run_tokenizer(stream : @mode.StringStream, st : PyState) -> String? {
  match st.tokenize {
    Base => token_base(stream, st)
    Str(d, single, outer) => token_string(d, single, outer, stream, st)
    FmtStr(d, single, outer) => token_fmt_string(d, single, outer, stream, st)
    Nested(depth, str_tok) => token_nested(depth, str_tok, stream, st)
  }
}

///|
fn push_py_scope(st : PyState) -> Unit {
  while top(st).ty != "py" {
    st.scopes.pop() |> ignore
  }
  st.scopes.push({
    offset: top(st).offset + st.conf.indent_unit,
    ty: "py",
    align: None,
  })
}

///|
let align_re : @js.RegExp = re("^[\\s\\[\\{\\(]*(?:#|$)")

///|
fn push_bracket_scope(
  stream : @mode.StringStream,
  st : PyState,
  ty : String,
) -> Unit {
  let align = if stream.matches(align_re, consume=false) {
    None
  } else {
    Some(stream.column() + 1)
  }
  st.scopes.push({ offset: st.indent + st.conf.hanging_indent, ty, align, })
}

///|
fn dedent(stream : @mode.StringStream, st : PyState) -> Bool {
  let indented = stream.indentation()
  while st.scopes.length() > 1 && top(st).offset > indented {
    if top(st).ty != "py" {
      return true
    }
    st.scopes.pop() |> ignore
  }
  top(st).offset != indented
}

///|
let non_space_re : @js.RegExp = re("\\S")

///|
let line_end_re : @js.RegExp = re("^\\s*(?:#|$)")

///|
let string_comment_re : @js.RegExp = re("string|comment")

///|
fn token_lexer(stream : @mode.StringStream, st : PyState) -> String? {
  let conf = st.conf
  if stream.sol() {
    st.beginning_of_line = true
    st.dedent = false
  }
  let mut style = run_tokenizer(stream, st)
  let current = stream.current()
  // Handle decorators
  if st.beginning_of_line && current == "@" {
    return if stream.matches(conf.identifiers, consume=false) {
      Some("meta")
    } else if conf.py3 {
      Some("operator")
    } else {
      Some("error")
    }
  }
  if non_space_re.matches(current) {
    st.beginning_of_line = false
  }
  if (style == Some("variable") || style == Some("builtin")) &&
    st.last_token == Some("meta") {
    style = Some("meta")
  }
  // Handle scope changes.
  if current == "pass" || current == "return" {
    st.dedent = true
  }
  if current == "lambda" {
    st.lambda = true
  }
  if current == ":" &&
    !st.lambda &&
    top(st).ty == "py" &&
    stream.matches(line_end_re, consume=false) {
    push_py_scope(st)
  }
  if current.length() == 1 &&
    !string_comment_re.matches(style.unwrap_or("null")) {
    let open = @js.str_index_of("[({", current, 0)
    if open != -1 {
      push_bracket_scope(stream, st, @js.str_slice("])}", open, open + 1))
    }
    let close = @js.str_index_of("])}", current, 0)
    if close != -1 {
      if top(st).ty == current {
        st.indent = st.scopes.pop().unwrap().offset - conf.hanging_indent
      } else {
        return Some("error")
      }
    }
  }
  if st.dedent && stream.eol() && top(st).ty == "py" && st.scopes.length() > 1 {
    st.scopes.pop() |> ignore
  }
  style
}

///|
impl @mode.ModeState for PyState with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for PyState with fn token(self, stream) {
  let add_err = self.error_token
  if add_err {
    self.error_token = false
  }
  let mut style = token_lexer(stream, self)
  match style {
    Some(s) if s != "comment" =>
      self.last_token = Some(
        if s == "keyword" || s == "punctuation" {
          stream.current()
        } else {
          s
        },
      )
    _ => ()
  }
  if style == Some("punctuation") {
    style = None
  }
  if stream.eol() && self.lambda {
    self.lambda = false
  }
  if add_err {
    Some(str_concat(style, " error"))
  } else {
    style
  }
}

///|
let closing_kw_re : @js.RegExp = re("^(else:|elif |except |finally:)")

///|
impl @mode.ModeState for PyState with fn indent(self, text_after, _) {
  match self.tokenize {
    Base => ()
    Str(_, _, _) | FmtStr(_, _, _) => return None
    Nested(_, _) => return Some(0)
  }
  let scope = top(self)
  let closing = scope.ty == @js.str_char_at(text_after, 0) ||
    (scope.ty == "py" && !self.dedent && closing_kw_re.matches(text_after))
  Some(
    match scope.align {
      Some(a) => a - (if closing { 1 } else { 0 })
      None =>
        scope.offset - (if closing { self.conf.hanging_indent } else { 0 })
    },
  )
}

///|
fn json_regexp(spec : @mode.ModeSpec, key : String) -> @js.RegExp? {
  match spec.get_string(key) {
    Some(s) => Some(re(s))
    None => None
  }
}

///|
fn json_words(spec : @mode.ModeSpec, key : String) -> Array[String] {
  match spec.get(key) {
    Some(Array(a)) =>
      a.filter_map(x => if x is String(s) { Some(s) } else { None })
    _ => []
  }
}

///|
/// Create a Python mode. Options include `version` (2 or 3, default 3),
/// `extra_keywords`, `extra_builtins`, `hangingIndent` and
/// `singleLineStringErrors`; `delimiters`, `operators` and `identifiers`
/// can be given as regexp sources.
pub fn python_mode(
  config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let version = match spec.get("version") {
    Some(Number(n, ..)) => n
    Some(String(s)) => @js.parse_float(s)
    _ => 3.0
  }
  let py3 = !(version < 3.0)
  let mut keywords = [..common_keywords, ..json_words(spec, "extra_keywords")]
  let mut builtins = [..common_builtins, ..json_words(spec, "extra_builtins")]
  if py3 {
    keywords = [
      ..keywords, "nonlocal", "None", "aiter", "anext", "async", "await", "breakpoint",
      "match", "case",
    ]
    builtins = [..builtins, "ascii", "bytes", "exec", "print"]
  } else {
    keywords = [..keywords, "exec", "print"]
    builtins = [
      ..builtins, "apply", "basestring", "buffer", "cmp", "coerce", "execfile", "file",
      "intern", "long", "raw_input", "reduce", "reload", "unichr", "unicode", "xrange",
      "None",
    ]
  }
  let operators = []
  for
    k in [
      "singleOperators", "doubleOperators", "doubleDelimiters", "tripleDelimiters",
    ] {
    match json_regexp(spec, k) {
      Some(r) => operators.push(r)
      None => ()
    }
  }
  operators.push(
    json_regexp(spec, "operators").unwrap_or(
      re("^([-+*/%\\/&|^]=?|[<>=]+|\\/\\/=?|\\*\\*=?|!=|[~!@]|\\.\\.\\.)"),
    ),
  )
  let conf : Conf = {
    indent_unit: config.indent_unit,
    delimiters: match json_regexp(spec, "delimiters") {
      Some(r) => r
      None =>
        json_regexp(spec, "singleDelimiters").unwrap_or(
          re("^[\\(\\)\\[\\]\\{\\}@,:`=;\\.\\\\]"),
        )
    },
    operators,
    hanging_indent: spec.get_int("hangingIndent").unwrap_or(config.indent_unit),
    py3,
    identifiers: json_regexp(spec, "identifiers").unwrap_or(
      if py3 {
        re("^[_A-Za-z\\u00A1-\\uFFFF][_A-Za-z0-9\\u00A1-\\uFFFF]*")
      } else {
        re("^[_A-Za-z][_A-Za-z0-9]*")
      },
    ),
    string_prefixes: if py3 {
      re("^(([rbuf]|(br)|(rb)|(fr)|(rf))?('{3}|\"{3}|['\"]))", flags="i")
    } else {
      re("^(([rubf]|(ur)|(br))?('{3}|\"{3}|['\"]))", flags="i")
    },
    keywords: word_regexp(keywords),
    builtins: word_regexp(builtins),
    single_line_string_errors: spec.get_bool("singleLineStringErrors"),
  }
  @mode.Mode::new(
    "python",
    base => {
      let st : PyState = {
        conf,
        tokenize: Base,
        scopes: [{ offset: base, ty: "py", align: None, }],
        indent: base,
        last_token: None,
        lambda: false,
        dedent: false,
        error_token: false,
        beginning_of_line: false,
      }
      st
    },
    has_indent=true,
    electric_input=re("^\\s*([\\}\\]\\)]|else:|elif |except |finally:)$"),
    line_comment="#",
    props={
      "fold": Json::string("indent"),
      "closeBrackets": { "triples": Json::string("'\"") },
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("python", python_mode)
  @mode.define_mime("text/x-python", @mode.ModeSpec::new("python"))
  @mode.define_mime(
    "text/x-cython",
    @mode.ModeSpec::new("python", options={
      "extra_keywords": Json::array(
        @js.str_split(
          "by cdef cimport cpdef ctypedef enum except extern gil include nogil property public readonly struct union DEF IF ELIF ELSE",
          " ",
        ).map(Json::string),
      ),
    }),
  )
}

///|
fn init {
  register()
}
