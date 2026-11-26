// SPARQL mode (port of mode/sparql/sparql.js).

///|
using @js {type RegExp}

///|
fn word_regexp(words : Array[String]) -> RegExp {
  RegExp::new("^(?:" + words.join("|") + ")$", flags="i")
}

///|
let ops : RegExp = word_regexp([
  "str", "lang", "langmatches", "datatype", "bound", "sameterm", "isiri", "isuri",
  "iri", "uri", "bnode", "count", "sum", "min", "max", "avg", "sample", "group_concat",
  "rand", "abs", "ceil", "floor", "round", "concat", "substr", "strlen", "replace",
  "ucase", "lcase", "encode_for_uri", "contains", "strstarts", "strends", "strbefore",
  "strafter", "year", "month", "day", "hours", "minutes", "seconds", "timezone",
  "tz", "now", "uuid", "struuid", "md5", "sha1", "sha256", "sha384", "sha512", "coalesce",
  "if", "strlang", "strdt", "isnumeric", "regex", "exists", "isblank", "isliteral",
  "a", "bind",
])

///|
let keywords : RegExp = word_regexp([
  "base", "prefix", "select", "distinct", "reduced", "construct", "describe", "ask",
  "from", "named", "where", "order", "limit", "offset", "filter", "optional", "graph",
  "by", "asc", "desc", "as", "having", "undef", "values", "group", "minus", "in",
  "not", "service", "silent", "using", "insert", "delete", "union", "true", "false",
  "with", "data", "copy", "to", "move", "add", "create", "drop", "clear", "load",
  "into",
])

///|
let operator_chars : RegExp = RegExp::new("[*+\\-<>=&|\\^\\/!\\?]")

///|
let pn_chars : String = "[A-Za-z_\\-0-9]"

///|
let prefix_start : RegExp = RegExp::new("[A-Za-z]")

///|
let prefix_remainder : RegExp = RegExp::new(
  "((" + pn_chars + "|\\.)*(" + pn_chars + "))?:",
)

///|
let space_re : RegExp = RegExp::new("\\s")

///|
let iri_guard_re : RegExp = RegExp::new("^[\\s\\u00a0=]")

///|
let iri_re : RegExp = RegExp::new("^[^\\s\\u00a0>]*>?")

///|
let punc_re : RegExp = RegExp::new("[{}\\(\\),\\.;\\[\\]]")

///|
let lang_re : RegExp = RegExp::new("[a-z\\d\\-]", flags="i")

///|
let word_re : RegExp = RegExp::new("[_\\w\\d]")

///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv enum Tok {
  Base
  Literal(String)
}

///|
priv struct SparqlState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut tokenize : Tok
  mut context : Ctx?
  mut indent : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : SparqlState) -> String? {
  let ch = stream.next().unwrap_or("")
  state.cur_punc.val = None
  if ch == "$" || ch == "?" {
    if ch == "?" && stream.matches(space_re, consume=false) {
      return Some("operator")
    }
    ignore(stream.match_re(var_name_re))
    Some("variable-2")
  } else if ch == "<" && !stream.matches(iri_guard_re, consume=false) {
    ignore(stream.match_re(iri_re))
    Some("atom")
  } else if ch == "\"" || ch == "'" {
    state.tokenize = Literal(ch)
    token_literal(ch, stream, state)
  } else if punc_re.matches(ch) {
    state.cur_punc.val = Some(ch)
    Some("bracket")
  } else if ch == "#" {
    stream.skip_to_end()
    Some("comment")
  } else if operator_chars.matches(ch) {
    Some("operator")
  } else if ch == ":" {
    ignore(stream.match_re(pn_local_re))
    Some("atom")
  } else if ch == "@" {
    ignore(stream.eat_while_re(lang_re))
    Some("meta")
  } else if prefix_start.matches(ch) && stream.matches(prefix_remainder) {
    ignore(stream.match_re(pn_local_re))
    Some("atom")
  } else {
    ignore(stream.eat_while_re(word_re))
    let word = stream.current()
    if ops.matches(word) {
      Some("builtin")
    } else if keywords.matches(word) {
      Some("keyword")
    } else {
      Some("variable")
    }
  }
}

///|
fn token_literal(
  quote : String,
  stream : @mode.StringStream,
  state : SparqlState,
) -> String? {
  let mut escaped = false
  while stream.next() is Some(ch) {
    if ch == quote && !escaped {
      state.tokenize = Base
      break
    }
    escaped = !escaped && ch == "\\"
  }
  Some("string")
}

///|
fn push_context(state : SparqlState, type_ : String, col : Int32) -> Unit {
  state.context = Some({
    prev: state.context,
    indent: state.indent,
    col,
    type_,
    align: None,
  })
}

///|
fn pop_context(state : SparqlState) -> Unit {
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
impl @mode.ModeState for SparqlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for SparqlState with fn token(self, stream) {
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
  let style = match state.tokenize {
    Base => token_base(stream, state)
    Literal(q) => token_literal(q, stream, state)
  }
  if style != Some("comment") {
    match state.context {
      Some(c) if c.align is None && c.type_ != "pattern" => c.align = Some(true)
      _ => ()
    }
  }
  let is_pattern = fn() {
    match state.context {
      Some(c) => c.type_ == "pattern"
      None => false
    }
  }
  match state.cur_punc.val {
    Some("(") => push_context(state, ")", stream.column())
    Some("[") => push_context(state, "]", stream.column())
    Some("{") => push_context(state, "}", stream.column())
    Some("]" | "}" | ")" as p) => {
      while is_pattern() {
        pop_context(state)
      }
      match state.context {
        Some(c) if c.type_ == p => {
          pop_context(state)
          if p == "}" && is_pattern() {
            pop_context(state)
          }
        }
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
impl @mode.ModeState for SparqlState with fn indent(self, text_after, _line) {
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
      if c.type_ == "pattern" {
        Some(c.col)
      } else if c.align == Some(true) {
        Some(c.col + (if closing { 0 } else { 1 }))
      } else {
        Some(c.indent + (if closing { 0 } else { self.indent_unit }))
      }
    }
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sparql", (config, _) => {
    let cur_punc : Ref[String?] = { val: None, }
    @mode.Mode::new(
      "sparql",
      _ => {
        let st : SparqlState = {
          indent_unit: config.indent_unit,
          cur_punc,
          tokenize: Base,
          context: None,
          indent: 0,
        }
        st
      },
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("application/sparql-query", @mode.ModeSpec::new("sparql"))
}

///|
fn init {
  register()
}
