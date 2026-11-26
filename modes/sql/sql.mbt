// SQL mode (port of mode/sql/sql.js), with all upstream dialects.

///|
using @js {type RegExp, type JsVal}

///|
fn re(s : String, flags~ : String = "") -> RegExp {
  RegExp::new(s, flags~)
}

///|
priv enum Words {
  Set(Map[String, Unit])
  Foreign(JsVal)
}

///|
fn Words::has(self : Words, w : String) -> Bool {
  match self {
    Set(m) => m.contains(w)
    Foreign(o) => o.has(w)
  }
}

///|
fn words(s : String) -> Words {
  let m : Map[String, Unit] = Map([])
  for w in @js.str_split(s, " ") {
    m[w] = ()
  }
  Set(m)
}

///|
priv enum Tok {
  Base
  Literal(String, Bool)
  EscapeConstant
  Comment(Int32)
}

///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv struct Conf {
  indent_unit : Int32
  client : Words
  atoms : Words
  builtin : Words
  keywords : Words
  operator_chars : RegExp
  support : Words
  hooks : Map[String, (@mode.StringStream, SqlState) -> String??]
  date_sql : Words
  backslash_string_escapes : Bool
  brackets : RegExp
  punctuation : RegExp
}

///|
priv struct SqlState {
  conf : Conf
  mut tokenize : Tok
  mut context : Ctx?
  mut indent : Int32
}

///|
let hex_re : RegExp = re("^[xX][0-9a-fA-F]+")

///|
let hex_str_re : RegExp = re("^'[0-9a-fA-F]*'")

///|
let bin_str_re : RegExp = re("^'[01]*'")

///|
let bin_re : RegExp = re("^b[01]+")

///|
let number_re : RegExp = re("^[0-9]*(\\.[0-9]+)?([eE][-+]?[0-9]+)?")

///|
let decimalless_re : RegExp = re("^\\.(?!\\.)")

///|
let charset_re : RegExp = re("[a-z][a-z0-9]*", flags="i")

///|
let zeroless_re : RegExp = re("^(?:\\d+(?:e[+-]?\\d+)?)", flags="i")

///|
let dots_re : RegExp = re("^\\.+")

///|
let member_re : RegExp = re("^[\\w\\d_$#]+")

///|
let odbc_date_sq_re : RegExp = re("^( )*(d|D|t|T|ts|TS)( )*'[^']*'( )*}")

///|
let odbc_date_dq_re : RegExp = re("^( )*(d|D|t|T|ts|TS)( )*\"[^\"]*\"( )*}")

///|
let word_re : RegExp = re("^[_\\w\\d]")

///|
let date_sq_re : RegExp = re("^( )+'[^']*'")

///|
let date_dq_re : RegExp = re("^( )+\"[^\"]*\"")

///|
fn token_base(stream : @mode.StringStream, state : SqlState) -> String? {
  let conf = state.conf
  let support = conf.support
  let ch = stream.next().unwrap_or("")
  // call hooks from the mime type
  match conf.hooks.get(ch) {
    Some(h) =>
      match h(stream, state) {
        Some(r) => return r
        None => ()
      }
    None => ()
  }
  let code = if ch == "" { 0 } else { ch.code_unit_at(0).to_int() }
  if support.has("hexNumber") &&
    (
      (ch == "0" && stream.matches(hex_re)) ||
      ((ch == "x" || ch == "X") && stream.matches(hex_str_re))
    ) {
    // hex
    Some("number")
  } else if support.has("binaryNumber") &&
    (
      ((ch == "b" || ch == "B") && stream.matches(bin_str_re)) ||
      (ch == "0" && stream.matches(bin_re))
    ) {
    // bitstring
    Some("number")
  } else if code > 47 && code < 58 {
    // numbers
    ignore(stream.match_re(number_re))
    if support.has("decimallessFloat") {
      ignore(stream.match_re(decimalless_re))
    }
    Some("number")
  } else if ch == "?" &&
    (stream.eat_space() || stream.eol() || stream.eat(";") is Some(_)) {
    // placeholders
    Some("variable-3")
  } else if ch == "'" || (ch == "\"" && support.has("doubleQuote")) {
    // strings
    state.tokenize = Literal(ch, false)
    token_literal(ch, false, stream, state)
  } else if (
      (support.has("nCharCast") && (ch == "n" || ch == "N")) ||
      (support.has("charsetCast") && ch == "_" && stream.matches(charset_re))
    ) &&
    (stream.peek() == Some("'") || stream.peek() == Some("\"")) {
    // charset casting: _utf8'str', N'str', n'str'
    Some("keyword")
  } else if support.has("escapeConstant") &&
    (ch == "e" || ch == "E") &&
    (
      stream.peek() == Some("'") ||
      (stream.peek() == Some("\"") && support.has("doubleQuote"))
    ) {
    // escape constant: E'str', e'str'
    state.tokenize = EscapeConstant
    Some("keyword")
  } else if support.has("commentSlashSlash") &&
    ch == "/" &&
    stream.eat("/") is Some(_) {
    // 1-line comment
    stream.skip_to_end()
    Some("comment")
  } else if (support.has("commentHash") && ch == "#") ||
    (
      ch == "-" &&
      stream.eat("-") is Some(_) &&
      (!support.has("commentSpaceRequired") || stream.eat(" ") is Some(_))
    ) {
    // 1-line comments
    stream.skip_to_end()
    Some("comment")
  } else if ch == "/" && stream.eat("*") is Some(_) {
    // multi-line comments
    state.tokenize = Comment(1)
    token_comment(1, stream, state)
  } else if ch == "." {
    // .1 for 0.1
    if support.has("zerolessFloat") && stream.matches(zeroless_re) {
      return Some("number")
    }
    if stream.matches(dots_re) {
      return None
    }
    if stream.matches(member_re) {
      return Some("variable-2")
    }
    None
  } else if conf.operator_chars.matches(ch) {
    // operators
    ignore(stream.eat_while_re(conf.operator_chars))
    Some("operator")
  } else if conf.brackets.matches(ch) {
    // brackets
    Some("bracket")
  } else if conf.punctuation.matches(ch) {
    // punctuation
    ignore(stream.eat_while_re(conf.punctuation))
    Some("punctuation")
  } else if ch == "{" &&
    (stream.matches(odbc_date_sq_re) || stream.matches(odbc_date_dq_re)) {
    // dates (weird ODBC syntax)
    Some("number")
  } else {
    ignore(stream.eat_while_re(word_re))
    let word = @js.to_lower(stream.current())
    // dates (standard SQL syntax)
    if conf.date_sql.has(word) &&
      (stream.matches(date_sq_re) || stream.matches(date_dq_re)) {
      return Some("number")
    }
    if conf.atoms.has(word) {
      return Some("atom")
    }
    if conf.builtin.has(word) {
      return Some("type")
    }
    if conf.keywords.has(word) {
      return Some("keyword")
    }
    if conf.client.has(word) {
      return Some("builtin")
    }
    None
  }
}

///|
/// 'string', with char specified in quote escaped by '\'
fn token_literal(
  quote : String,
  backslash_escapes : Bool,
  stream : @mode.StringStream,
  state : SqlState,
) -> String? {
  let mut escaped = false
  while stream.next() is Some(ch) {
    if ch == quote && !escaped {
      state.tokenize = Base
      break
    }
    escaped = (state.conf.backslash_string_escapes || backslash_escapes) &&
      !escaped &&
      ch == "\\"
  }
  Some("string")
}

///|
let comment_re : RegExp = re("^.*?(\\/\\*|\\*\\/)")

///|
fn token_comment(
  depth : Int32,
  stream : @mode.StringStream,
  state : SqlState,
) -> String? {
  match stream.match_re(comment_re) {
    None => stream.skip_to_end()
    Some(m) =>
      if m.group(1) == Some("/*") {
        state.tokenize = Comment(depth + 1)
      } else if depth > 1 {
        state.tokenize = Comment(depth - 1)
      } else {
        state.tokenize = Base
      }
  }
  Some("comment")
}

///|
fn run_tok(stream : @mode.StringStream, state : SqlState) -> String? {
  match state.tokenize {
    Base => token_base(stream, state)
    Literal(q, b) => token_literal(q, b, stream, state)
    EscapeConstant => {
      let q = stream.next().unwrap_or("")
      state.tokenize = Literal(q, true)
      token_literal(q, true, stream, state)
    }
    Comment(d) => token_comment(d, stream, state)
  }
}

// ---- Hooks ------------------------------------------------------------------

///|
/// `identifier`, or "identifier" when `quote` is a double quote.
fn hook_identifier(quote : String, stream : @mode.StringStream) -> String? {
  while stream.next() is Some(ch) {
    if ch == quote && stream.eat(quote) is None {
      return Some("variable-2")
    }
  }
  stream.back_up(stream.current().length() - 1)
  if stream.eat_while_re(re("\\w")) {
    Some("variable-2")
  } else {
    None
  }
}

///|
let var_sq_re : RegExp = re("^.*'")

///|
let var_dq_re : RegExp = re("^.*\"")

///|
let var_bq_re : RegExp = re("^.*`")

///|
let var_name_re : RegExp = re("^[0-9a-zA-Z$\\.\\_]+")

///|
fn hook_var(stream : @mode.StringStream) -> String? {
  if stream.eat("@") is Some(_) {
    ignore(stream.match_str("session."))
    ignore(stream.match_str("local."))
    ignore(stream.match_str("global."))
  }
  if stream.eat("'") is Some(_) {
    ignore(stream.match_re(var_sq_re))
    Some("variable-2")
  } else if stream.eat("\"") is Some(_) {
    ignore(stream.match_re(var_dq_re))
    Some("variable-2")
  } else if stream.eat("`") is Some(_) {
    ignore(stream.match_re(var_bq_re))
    Some("variable-2")
  } else if stream.matches(var_name_re) {
    Some("variable-2")
  } else {
    None
  }
}

///|
let client_cmd_re : RegExp = re("^[a-zA-Z.#!?]")

///|
fn hook_client(stream : @mode.StringStream) -> String? {
  // \N means NULL
  if stream.eat("N") is Some(_) {
    return Some("atom")
  }
  // \g, etc
  if stream.matches(client_cmd_re) {
    Some("variable-2")
  } else {
    None
  }
}

///|
fn native_hook(name : String) -> ((@mode.StringStream, SqlState) -> String??)? {
  match name {
    "var" => Some((stream, _) => Some(hook_var(stream)))
    "identifier" => Some((stream, _) => Some(hook_identifier("`", stream)))
    "identifierDoublequote" =>
      Some((stream, _) => Some(hook_identifier("\"", stream)))
    "client" => Some((stream, _) => Some(hook_client(stream)))
    _ => None
  }
}

// ---- Options ----------------------------------------------------------------

///|
fn spec_words(spec : @mode.ModeSpec, key : String) -> Words? {
  match spec.get(key) {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(v) => Some(Foreign(v))
        None => {
          let m : Map[String, Unit] = Map([])
          for k, _ in o {
            m[k] = ()
          }
          Some(Set(m))
        }
      }
    _ => None
  }
}

///|
fn spec_regexp(spec : @mode.ModeSpec, key : String) -> RegExp? {
  match spec.get(key) {
    Some(Object({ "$regexp": String(src), "flags"? : flags, .. })) =>
      Some(
        re(
          src,
          flags=match flags {
            Some(String(f)) => f
            _ => ""
          },
        ),
      )
    Some(j) =>
      match @mode.foreign_value(j) {
        Some(v) if v.is_regexp() => Some(RegExp::from_jsval(v))
        _ => None
      }
    None => None
  }
}

///|
fn spec_hooks(
  spec : @mode.ModeSpec,
) -> Map[String, (@mode.StringStream, SqlState) -> String??] {
  let hooks : Map[String, (@mode.StringStream, SqlState) -> String??] = Map([])
  match spec.get("hooks") {
    Some(Object(o) as j) =>
      match @mode.foreign_value(j) {
        Some(obj) =>
          for k in obj.keys() {
            let f = obj.get(k)
            if f.is_function() {
              hooks[k] = (stream, state) => {
                let r = @mode.call_foreign(f, stream, state, [])
                if r.is_bool() && !r.as_bool() {
                  None
                } else if r.is_nullish() {
                  Some(None)
                } else {
                  Some(Some(r.as_string()))
                }
              }
            }
          }
        None =>
          for k, v in o {
            if v is String(name) && native_hook(name) is Some(h) {
              hooks[k] = h
            }
          }
      }
    _ => ()
  }
  hooks
}

///|
let sql_keywords : String = "alter and as asc between by count create delete desc distinct drop from group having in insert into is join like not on or order select set table union update values where limit "

///|
let default_builtin : String = "bool boolean bit blob enum long longblob longtext medium mediumblob mediumint mediumtext time timestamp tinyblob tinyint tinytext text bigint int int1 int2 int3 int4 int8 integer float float4 float8 double char varbinary varchar varcharacter precision real date datetime year unsigned signed decimal numeric"

///|
impl @mode.ModeState for SqlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SqlState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    match state.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
  }
  if state.tokenize is Base && stream.eat_space() {
    return None
  }
  let style = run_tok(stream, state)
  if style == Some("comment") {
    return style
  }
  match state.context {
    Some(c) if c.align is None => c.align = Some(true)
    _ => ()
  }
  let tok = stream.current()
  if tok == "(" || tok == "[" {
    state.context = Some({
      prev: state.context,
      indent: stream.indentation(),
      col: stream.column(),
      type_: if tok == "(" {
        ")"
      } else {
        "]"
      },
      align: None,
    })
  } else {
    match state.context {
      Some(c) if c.type_ == tok => {
        state.indent = c.indent
        state.context = c.prev
      }
      _ => ()
    }
  }
  style
}

///|
impl @mode.ModeState for SqlState with fn indent(self, text_after, _line) {
  match self.context {
    None => None
    Some(cx) => {
      let closing = @js.str_char_at(text_after, 0) == cx.type_
      if cx.align == Some(true) {
        Some(cx.col + (if closing { 0 } else { 1 }))
      } else {
        Some(cx.indent + (if closing { 0 } else { self.conf.indent_unit }))
      }
    }
  }
}

///|
pub fn sql_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let support = spec_words(spec, "support").unwrap_or(Set(Map([])))
  let conf : Conf = {
    indent_unit: config.indent_unit,
    client: spec_words(spec, "client").unwrap_or(Set(Map([]))),
    atoms: spec_words(spec, "atoms").unwrap_or(words("false true null")),
    builtin: spec_words(spec, "builtin").unwrap_or(words(default_builtin)),
    keywords: spec_words(spec, "keywords").unwrap_or(words(sql_keywords)),
    operator_chars: spec_regexp(spec, "operatorChars").unwrap_or(
      re("^[*+\\-%<>!=&|~^\\/]"),
    ),
    support,
    hooks: spec_hooks(spec),
    date_sql: spec_words(spec, "dateSQL").unwrap_or(
      words("date time timestamp"),
    ),
    backslash_string_escapes: !(spec.get("backslashStringEscapes")
    is Some(False)),
    brackets: spec_regexp(spec, "brackets").unwrap_or(re("^[\\{}\\(\\)\\[\\]]")),
    punctuation: spec_regexp(spec, "punctuation").unwrap_or(re("^[;.,:]")),
  }
  let line_comment = if support.has("commentSlashSlash") {
    "//"
  } else if support.has("commentHash") {
    "#"
  } else {
    "--"
  }
  @mode.Mode::new(
    "sql",
    _ => {
      let st : SqlState = { conf, tokenize: Base, context: None, indent: 0, }
      st
    },
    has_indent=true,
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment~,
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "config": Json::object(spec.options),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sql", sql_mode)
  for entry in sql_mimes {
    let (mime, text) = entry
    let spec = @json.parse(text) catch { _ => Json::null() }
    @mode.define_mime(mime, @mode.ModeSpec::from_json(spec))
  }
}

///|
fn init {
  register()
}
