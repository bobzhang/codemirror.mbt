///|
let keywords : Set[String] = Set::from_array([
  "abs", "acos", "aj", "aj0", "all", "and", "any", "asc", "asin", "asof", "atan",
  "attr", "avg", "avgs", "bin", "by", "ceiling", "cols", "cor", "cos", "count", "cov",
  "cross", "csv", "cut", "delete", "deltas", "desc", "dev", "differ", "distinct",
  "div", "do", "each", "ej", "enlist", "eval", "except", "exec", "exit", "exp", "fby",
  "fills", "first", "fkeys", "flip", "floor", "from", "get", "getenv", "group", "gtime",
  "hclose", "hcount", "hdel", "hopen", "hsym", "iasc", "idesc", "if", "ij", "in",
  "insert", "inter", "inv", "key", "keys", "last", "like", "list", "lj", "load",
  "log", "lower", "lsq", "ltime", "ltrim", "mavg", "max", "maxs", "mcount", "md5",
  "mdev", "med", "meta", "min", "mins", "mmax", "mmin", "mmu", "mod", "msum", "neg",
  "next", "not", "null", "or", "over", "parse", "peach", "pj", "plist", "prd", "prds",
  "prev", "prior", "rand", "rank", "ratios", "raze", "read0", "read1", "reciprocal",
  "reverse", "rload", "rotate", "rsave", "rtrim", "save", "scan", "select", "set",
  "setenv", "show", "signum", "sin", "sqrt", "ss", "ssr", "string", "sublist", "sum",
  "sums", "sv", "system", "tables", "tan", "til", "trim", "txf", "type", "uj", "ungroup",
  "union", "update", "upper", "upsert", "value", "var", "view", "views", "vs", "wavg",
  "where", "where", "while", "within", "wj", "wj1", "wsum", "xasc", "xbar", "xcol",
  "xcols", "xdesc", "xexp", "xgroup", "xkey", "xlog", "xprev", "xrank",
])

///|
priv enum Phase {
  Base
  BlockComment
  ToEnd
  Quoted
}

///|
pub struct State {
  priv mut phase : Phase
}

///|
/// Start a q/kdb+ source document.
pub fn State::new() -> State {
  { phase: Base, }
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn lone_backslash(line : String, start : Int32) -> Bool {
  line.get(start) == Some('\\') &&
  @tokenizer.whitespace_end(line, start + 1) == line.length()
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('|'
  | '/'
  | '&'
  | '^'
  | '!'
  | '+'
  | ':'
  | '\\'
  | '-'
  | '*'
  | '%'
  | '$'
  | '='
  | '~'
  | '#'
  | ';'
  | '@'
  | '>'
  | '<'
  | '.'
  | ','
  | '?'
  | '_'
  | '\'')
}

///|
fn bracket(c : UInt16) -> Bool {
  c is ('{' | '}' | '(' | ')' | '[' | ']')
}

///|
fn numeric(line : String, at : Int32) -> (Int32, String) {
  // Entry is always an ASCII digit, or a dot followed by one. Temporal
  // patterns have priority when a decimal shares their prefix.
  lexmatch line[at:] with longest {
    (
      re"^[0-9]{4}[.][0-9]{2}(m|[.][0-9]{2}([DT]([0-9]{2}(:[0-9]{2}(:[0-9]{2}([.][0-9]{1,9})?)?)?)?)?)" as t,
      after=_,
    ) => (at + t.length(), "temporal")
    (
      re"^[0-9]+D([0-9]{2}(:[0-9]{2}(:[0-9]{2}([.][0-9]{1,9})?)?)?)" as t,
      after=_,
    ) => (at + t.length(), "temporal")
    (re"^[0-9]{2}:[0-9]{2}(:[0-9]{2}([.][0-9]{1,9})?)?" as t, after=_) =>
      (at + t.length(), "temporal")
    (re"^[0-9]+[ptuv]" as t, after=_) => (at + t.length(), "temporal")
    (re"^0[NwW]|^0x[0-9a-fA-F]*|^[01]+b|^[0-9]+[chijn]" as n, after=_) =>
      (at + n.length(), "number")
    (re"^[0-9]*([.][0-9]*)?(e[+\-]?[0-9]+)?[ef]?" as n, after=_) =>
      (at + n.length(), "number")
  }
}

///|
fn State::quoted(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos < 0 {
    return (pos + 1, Some("string"))
  }
  let mut escaped = false
  for i in pos..<line.length() {
    let c = line[i]
    if c == '"' && !escaped {
      self.phase = Base
      return (i + 1, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  (line.length().max(pos), Some("string"))
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let ch = line.get(pos)
  let from = slice_index(line, start)
  match self.phase {
    BlockComment => {
      if sol && ch == Some('\\') && lone_backslash(line, from) {
        self.phase = Base
      }
      return (line.length(), Some("comment"))
    }
    ToEnd => return (line.length(), Some("comment"))
    Quoted => return self.quoted(line, pos)
    Base => ()
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  if sol && ch == Some('/') {
    let mut end = line.length()
    while end > from && @tokenizer.is_space(line[end - 1]) {
      end -= 1
    }
    if end > from && line[end - 1] == '/' {
      self.phase = BlockComment
    }
    return (line.length(), Some("comment"))
  }
  if sol && ch == Some('\\') {
    if next >= line.length() ||
      (line.get(next) is Some(c) && @tokenizer.is_space(c)) {
      if lone_backslash(line, from) {
        self.phase = ToEnd
      }
      return (line.length(), Some("comment"))
    }
    return (next, Some("builtin"))
  }
  if ch is Some(c) && @tokenizer.is_space(c) {
    return if line.get(next) == Some('/') {
      (line.length(), Some("comment"))
    } else {
      (next, Some("whitespace"))
    }
  }
  if ch == Some('"') {
    self.phase = Quoted
    return self.quoted(line, next)
  }
  if ch == Some('\u0060') {
    return (
      @lexer.take_while(line, next, c => {
        @lexer.ascii_word(c) || c is (':' | '/' | '.')
      }),
      Some("symbol"),
    )
  }
  if ch is Some('0'..<='9') ||
    (ch == Some('.') && line.get(next) is Some('0'..<='9')) {
    let (end, style) = numeric(line, pos)
    match line.get(end) {
      None => return (end, Some(style))
      Some(c) if @tokenizer.is_space(c) ||
        (operator(c) && c != '.') ||
        bracket(c) ||
        c == '"' => return (end, Some(style))
      _ => return (end + 1, Some("error"))
    }
  }
  if ch is Some('A'..<='Z' | 'a'..<='z' | '.') {
    let end = @lexer.take_while(line, next, c => {
      @lexer.ascii_word(c) || c == '.'
    })
    let style = if keywords.contains(
        line.unsafe_view(start=from, end=end.max(from)).to_owned(),
      ) {
      "keyword"
    } else {
      "variable"
    }
    return (end, Some(style))
  }
  if ch is Some(c) && (operator(c) || bracket(c)) {
    (next, None)
  } else {
    (next, Some("error"))
  }
}

///|
/// Highlight one line, carrying multiline strings and both block-comment forms.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, pos, pos == 0))
}

///|
/// Highlight an entire q source file using line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
