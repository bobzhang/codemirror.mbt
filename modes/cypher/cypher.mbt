// Cypher mode (port of mode/cypher/cypher.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^(?:" + words.join("|") + ")$", flags="i")
}

///|
let funcs : RegExp = word_regexp([
  "abs", "acos", "allShortestPaths", "asin", "atan", "atan2", "avg", "ceil", "coalesce",
  "collect", "cos", "cot", "count", "degrees", "e", "endnode", "exp", "extract",
  "filter", "floor", "haversin", "head", "id", "keys", "labels", "last", "left",
  "length", "log", "log10", "lower", "ltrim", "max", "min", "node", "nodes", "percentileCont",
  "percentileDisc", "pi", "radians", "rand", "range", "reduce", "rel", "relationship",
  "relationships", "replace", "reverse", "right", "round", "rtrim", "shortestPath",
  "sign", "sin", "size", "split", "sqrt", "startnode", "stdev", "stdevp", "str",
  "substring", "sum", "tail", "tan", "timestamp", "toFloat", "toInt", "toString",
  "trim", "type", "upper",
])

///|
let preds : RegExp = word_regexp([
  "all", "and", "any", "contains", "exists", "has", "in", "none", "not", "or", "single",
  "xor",
])

///|
let keywords : RegExp = word_regexp([
  "as", "asc", "ascending", "assert", "by", "case", "commit", "constraint", "create",
  "csv", "cypher", "delete", "desc", "descending", "detach", "distinct", "drop",
  "else", "end", "ends", "explain", "false", "fieldterminator", "foreach", "from",
  "headers", "in", "index", "is", "join", "limit", "load", "match", "merge", "null",
  "on", "optional", "order", "periodic", "profile", "remove", "return", "scan", "set",
  "skip", "start", "starts", "then", "true", "union", "unique", "unwind", "using",
  "when", "where", "with", "call", "yield",
])

///|
let system_keywords : RegExp = word_regexp([
  "access", "active", "assign", "all", "alter", "as", "catalog", "change", "copy",
  "create", "constraint", "constraints", "current", "database", "databases", "dbms",
  "default", "deny", "drop", "element", "elements", "exists", "from", "grant", "graph",
  "graphs", "if", "index", "indexes", "label", "labels", "management", "match", "name",
  "names", "new", "node", "nodes", "not", "of", "on", "or", "password", "populated",
  "privileges", "property", "read", "relationship", "relationships", "remove", "replace",
  "required", "revoke", "role", "roles", "set", "show", "start", "status", "stop",
  "suspended", "to", "traverse", "type", "types", "user", "users", "with", "write",
])

///|
let operator_chars : RegExp = RegExp::new("[*+\\-<>=&|~%^]")

///|
let dq_re : RegExp = RegExp::new("^[^\"]*\"")

///|
let sq_re : RegExp = RegExp::new("^[^']*'")

///|
let punc_re : RegExp = RegExp::new("[{}\\(\\),\\.;\\[\\]]")

///|
let word_re : RegExp = RegExp::new("[_\\w\\d]")

///|
let atom_re : RegExp = RegExp::new("[\\w\\d_\\-]")

///|
/// Contexts are shared between copies of the state, as in the original.
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv struct CypherState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut context : Ctx?
  mut indent : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : CypherState) -> String? {
  state.cur_punc.val = None
  let ch = stream.next().unwrap_or("")
  if ch == "\"" {
    ignore(stream.match_re(dq_re))
    return Some("string")
  }
  if ch == "'" {
    ignore(stream.match_re(sq_re))
    return Some("string")
  }
  if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    Some("node")
  } else if ch == "/" && stream.eat("/") is Some(_) {
    stream.skip_to_end()
    Some("comment")
  } else if operator_chars.matches(ch) {
    ignore(stream.eat_while_re(operator_chars))
    None
  } else {
    ignore(stream.eat_while_re(word_re))
    if stream.eat(":") is Some(_) {
      ignore(stream.eat_while_re(atom_re))
      return Some("atom")
    }
    let word = stream.current()
    if funcs.matches(word) {
      return Some("builtin")
    }
    if preds.matches(word) {
      return Some("def")
    }
    if keywords.matches(word) || system_keywords.matches(word) {
      return Some("keyword")
    }
    Some("variable")
  }
}

///|
fn push_context(state : CypherState, type_ : String, col : Int32) -> Unit {
  state.context = Some({
    prev: state.context,
    indent: state.indent,
    col,
    type_,
    align: None,
  })
}

///|
fn pop_context(state : CypherState) -> Unit {
  match state.context {
    Some(c) => {
      state.indent = c.indent
      state.context = c.prev
    }
    None => ()
  }
}

///|
let value_style_re : RegExp = RegExp::new("atom|string|variable")

///|
impl @mode.ModeState for CypherState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for CypherState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    match state.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
    state.indent = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  let style = token_base(stream, state)
  if style != Some("comment") {
    match state.context {
      Some(c) if c.align is None && c.type_ != "pattern" => c.align = Some(true)
      _ => ()
    }
  }
  let cur_punc = state.cur_punc.val
  let is_pattern = fn() {
    match state.context {
      Some(c) => c.type_ == "pattern"
      None => false
    }
  }
  match cur_punc {
    Some("(") => push_context(state, ")", stream.column())
    Some("[") => push_context(state, "]", stream.column())
    Some("{") => push_context(state, "}", stream.column())
    Some("]" | "}" | ")" as p) => {
      while is_pattern() {
        pop_context(state)
      }
      match state.context {
        Some(c) if c.type_ == p => pop_context(state)
        _ => ()
      }
    }
    Some(".") if is_pattern() => pop_context(state)
    _ =>
      if value_style_re.matches(style.unwrap_or("null")) {
        match state.context {
          Some(c) =>
            if c.type_ == "}" || c.type_ == "]" {
              push_context(state, "pattern", stream.column())
            } else if c.type_ == "pattern" && c.align != Some(true) {
              c.align = Some(true)
              c.col = stream.column()
            }
          None => ()
        }
      }
  }
  style
}

///|
impl @mode.ModeState for CypherState with fn indent(self, text_after, _line) {
  let first_char = @js.str_char_at(text_after, 0)
  let mut context = self.context
  if first_char == "]" || first_char == "}" {
    while context is Some(c) && c.type_ == "pattern" {
      context = c.prev
    }
  }
  match context {
    None => Some(0)
    Some(c) => {
      let closing = first_char == c.type_
      if c.align == Some(true) {
        Some(c.col + (if closing { 0 } else { 1 }))
      } else {
        Some(c.indent + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
pub fn cypher_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let cur_punc : Ref[String?] = { val: None, }
  @mode.Mode::new(
    "cypher",
    _ => {
      let st : CypherState = {
        indent_unit: config.indent_unit,
        cur_punc,
        context: None,
        indent: 0,
      }
      st
    },
    has_indent=true,
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cypher", cypher_mode)
  @mode.define_mime("application/x-cypher-query", @mode.ModeSpec::new("cypher"))
}

///|
fn init {
  register()
}
