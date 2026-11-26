// q (kdb+) mode (port of mode/q/q.js).

///|
using @js {type RegExp}

///|
fn re(s : String) -> RegExp {
  RegExp::new(s)
}

///|
let keywords : RegExp = re(
  "^(" +
  [
    "abs", "acos", "aj", "aj0", "all", "and", "any", "asc", "asin", "asof", "atan",
    "attr", "avg", "avgs", "bin", "by", "ceiling", "cols", "cor", "cos", "count",
    "cov", "cross", "csv", "cut", "delete", "deltas", "desc", "dev", "differ", "distinct",
    "div", "do", "each", "ej", "enlist", "eval", "except", "exec", "exit", "exp",
    "fby", "fills", "first", "fkeys", "flip", "floor", "from", "get", "getenv", "group",
    "gtime", "hclose", "hcount", "hdel", "hopen", "hsym", "iasc", "idesc", "if",
    "ij", "in", "insert", "inter", "inv", "key", "keys", "last", "like", "list",
    "lj", "load", "log", "lower", "lsq", "ltime", "ltrim", "mavg", "max", "maxs",
    "mcount", "md5", "mdev", "med", "meta", "min", "mins", "mmax", "mmin", "mmu",
    "mod", "msum", "neg", "next", "not", "null", "or", "over", "parse", "peach",
    "pj", "plist", "prd", "prds", "prev", "prior", "rand", "rank", "ratios", "raze",
    "read0", "read1", "reciprocal", "reverse", "rload", "rotate", "rsave", "rtrim",
    "save", "scan", "select", "set", "setenv", "show", "signum", "sin", "sqrt", "ss",
    "ssr", "string", "sublist", "sum", "sums", "sv", "system", "tables", "tan", "til",
    "trim", "txf", "type", "uj", "ungroup", "union", "update", "upper", "upsert",
    "value", "var", "view", "views", "vs", "wavg", "where", "where", "while", "within",
    "wj", "wj1", "wsum", "xasc", "xbar", "xcol", "xcols", "xdesc", "xexp", "xgroup",
    "xkey", "xlog", "xprev", "xrank",
  ].join("|") +
  ")$",
)

///|
let e_re : RegExp = re("[|/&^!+:\\\\\\-*%$=~#;@><,?_\\'\\\"\\[\\(\\]\\)\\s{}]")

///|
let space_re : RegExp = re("\\s")

///|
let backslash_line_re : RegExp = re("^\\\\\\s*$")

///|
let symbol_re : RegExp = re("[A-Za-z\\d_:\\/.]")

///|
let digit_re : RegExp = re("\\d")

///|
let temporal_res : Array[RegExp] = [
  re(
    "^\\d{4}\\.\\d{2}(m|\\.\\d{2}([DT](\\d{2}(:\\d{2}(:\\d{2}(\\.\\d{1,9})?)?)?)?)?)",
  ),
  re("^\\d+D(\\d{2}(:\\d{2}(:\\d{2}(\\.\\d{1,9})?)?)?)"),
  re("^\\d{2}:\\d{2}(:\\d{2}(\\.\\d{1,9})?)?"),
  re("^\\d+[ptuv]{1}"),
]

///|
let number_res : Array[RegExp] = [
  re("^0[NwW]{1}"),
  re("^0x[\\da-fA-F]*"),
  re("^[01]+[b]{1}"),
  re("^\\d+[chijn]{1}"),
  re("-?\\d*(\\.\\d*)?(e[+\\-]?\\d+)?(e|f)?"),
]

///|
let ident_start_re : RegExp = re("[A-Za-z]|\\.")

///|
let ident_re : RegExp = re("[A-Za-z._\\d]")

///|
let operator_re : RegExp = re("[|/&^!+:\\\\\\-*%$=~#;@><\\.,?_\\']")

///|
let bracket_re : RegExp = re("[{}\\(\\[\\]\\)]")

///|
let line_comment_end_re : RegExp = re("\\/\\s*$")

///|
priv enum Tok {
  Base
  LineComment
  BlockComment
  CommentToEOF
  Str
}

///|
priv struct Ctx {
  prev : Ctx?
  indent : Int32
  mut col : Int32
  type_ : String
  mut align : Bool?
}

///|
priv struct QState {
  indent_unit : Int32
  cur_punc : Ref[String?]
  mut tokenize : Tok
  mut context : Ctx?
  mut indent : Int32
}

///|
fn token_base(stream : @mode.StringStream, state : QState) -> String? {
  let sol = stream.sol()
  let mut c = stream.next().unwrap_or("")
  state.cur_punc.val = None
  if sol {
    if c == "/" {
      state.tokenize = LineComment
      return run(LineComment, stream, state)
    } else if c == "\\" {
      if stream.eol() || space_re.matches(stream.peek().unwrap_or("undefined")) {
        stream.skip_to_end()
        if backslash_line_re.matches(stream.current()) {
          state.tokenize = CommentToEOF
          stream.skip_to_end()
        } else {
          state.tokenize = Base
        }
        return Some("comment")
      } else {
        state.tokenize = Base
        return Some("builtin")
      }
    }
  }
  if space_re.matches(c) {
    return if stream.peek() == Some("/") {
      stream.skip_to_end()
      Some("comment")
    } else {
      Some("whitespace")
    }
  }
  if c == "\"" {
    state.tokenize = Str
    return run(Str, stream, state)
  }
  if c == "`" {
    ignore(stream.eat_while_re(symbol_re))
    return Some("symbol")
  }
  if (c == "." && digit_re.matches(stream.peek().unwrap_or("undefined"))) ||
    digit_re.matches(c) {
    stream.back_up(1)
    let t = if temporal_res.iter().any(r => stream.matches(r)) {
      Some("temporal")
    } else if number_res.iter().any(r => stream.matches(r)) {
      Some("number")
    } else {
      None
    }
    match t {
      Some(_) => {
        match stream.peek() {
          None => return t
          Some(p) => {
            c = p
            if e_re.matches(c) {
              return t
            }
          }
        }
        ignore(stream.next())
        return Some("error")
      }
      None => {
        ignore(stream.next())
        return Some("error")
      }
    }
  }
  if ident_start_re.matches(c) {
    ignore(stream.eat_while_re(ident_re))
    return if keywords.matches(stream.current()) {
      Some("keyword")
    } else {
      Some("variable")
    }
  }
  if operator_re.matches(c) {
    return None
  }
  if bracket_re.matches(c) {
    return None
  }
  Some("error")
}

///|
fn run(tok : Tok, stream : @mode.StringStream, state : QState) -> String? {
  match tok {
    Base => token_base(stream, state)
    LineComment => {
      stream.skip_to_end()
      if line_comment_end_re.matches(stream.current()) {
        state.tokenize = BlockComment
        ignore(run(BlockComment, stream, state))
      } else {
        state.tokenize = Base
      }
      Some("comment")
    }
    BlockComment => {
      let f = stream.sol() && stream.peek() == Some("\\")
      stream.skip_to_end()
      if f && backslash_line_re.matches(stream.current()) {
        state.tokenize = Base
      }
      Some("comment")
    }
    CommentToEOF => {
      stream.skip_to_end()
      Some("comment")
    }
    Str => {
      let mut escaped = false
      let mut end = false
      while stream.next() is Some(next) {
        if next == "\"" && !escaped {
          end = true
          break
        }
        escaped = !escaped && next == "\\"
      }
      if end {
        state.tokenize = Base
      }
      Some("string")
    }
  }
}

///|
fn push_context(state : QState, type_ : String, col : Int32) -> Unit {
  state.context = Some({
    prev: state.context,
    indent: state.indent,
    col,
    type_,
    align: None,
  })
}

///|
fn pop_context(state : QState) -> Unit {
  match state.context {
    Some(c) => {
      state.indent = c.indent
      state.context = c.prev
    }
    None => ()
  }
}

///|
let value_style_re : RegExp = re("atom|string|variable")

///|
impl @mode.ModeState for QState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for QState with fn token(self, stream) {
  let state = self
  if stream.sol() {
    match state.context {
      Some(c) if c.align is None => c.align = Some(false)
      _ => ()
    }
    state.indent = stream.indentation()
  }
  let style = run(state.tokenize, stream, state)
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
impl @mode.ModeState for QState with fn indent(self, text_after, _line) {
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
pub fn q_mode(config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  let cur_punc : Ref[String?] = { val: None, }
  @mode.Mode::new(
    "q",
    _ => {
      let st : QState = {
        indent_unit: config.indent_unit,
        cur_punc,
        tokenize: Base,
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
  @mode.define_mode("q", q_mode)
  @mode.define_mime("text/x-q", @mode.ModeSpec::new("q"))
}

///|
fn init {
  register()
}
