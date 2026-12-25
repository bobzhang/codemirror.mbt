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
struct State {
  mut phase : Phase
}

///|
/// Start a q/kdb+ source document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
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
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn two_digits(line : String, at : Int32) -> Bool {
  line.get(at) is Some('0'..<='9') && line.get(at + 1) is Some('0'..<='9')
}

///|
/// A time starts at a two-digit hour. Minutes and seconds are optional
/// pairs. A fraction is valid only after seconds, with up to nine digits.
fn time_end(line : String, hour : Int32) -> Int32 {
  let mut end = hour + 2
  for _ in 0..<2 {
    if line.get(end) != Some(':') || !two_digits(line, end + 1) {
      return end
    }
    end += 3
  }
  if line.get(end) == Some('.') && line.get(end + 1) is Some('0'..<='9') {
    let first = end + 1
    end = first
    while end - first < 9 && line.get(end) is Some('0'..<='9') {
      end += 1
    }
  }
  end
}

///|
fn numeric(line : String, at : Int32) -> (Int32, String) {
  let digits = @lexer.take_while(line, at, digit)
  let suffix = line.get(digits)
  if digits - at == 4 && suffix == Some('.') && two_digits(line, digits + 1) {
    let month = digits + 3
    if line.get(month) == Some('m') {
      return (month + 1, "temporal")
    }
    if line.get(month) == Some('.') && two_digits(line, month + 1) {
      let day = month + 3
      if line.get(day) is Some('D' | 'T') {
        let hour = day + 1
        return (
          if two_digits(line, hour) {
            time_end(line, hour)
          } else {
            hour
          },
          "temporal",
        )
      }
      return (day, "temporal")
    }
  }
  if suffix == Some('D') && two_digits(line, digits + 1) {
    return (time_end(line, digits + 1), "temporal")
  }
  if digits - at == 2 && suffix == Some(':') && two_digits(line, digits + 1) {
    return (time_end(line, at), "temporal")
  }
  if digits > at {
    match suffix {
      Some('p' | 't' | 'u' | 'v') => return (digits + 1, "temporal")
      Some('c' | 'h' | 'i' | 'j' | 'n') => return (digits + 1, "number")
      Some('b') if @lexer.take_while(line, at, c => c is ('0' | '1')) == digits =>
        return (digits + 1, "number")
      _ => ()
    }
  }
  if digits == at + 1 && line[at] == '0' {
    match suffix {
      Some('N' | 'w' | 'W') => return (digits + 1, "number")
      Some('x') =>
        return (
          @lexer.take_while(line, digits + 1, c => {
            digit(c) || c is ('a'..<='f' | 'A'..<='F')
          }),
          "number",
        )
      _ => ()
    }
  }
  let mut end = if suffix == Some('.') {
    @lexer.take_while(line, digits + 1, digit)
  } else {
    digits
  }
  if line.get(end) == Some('e') {
    let exp = if line.get(end + 1) is Some('+' | '-') {
      end + 2
    } else {
      end + 1
    }
    let last = @lexer.take_while(line, exp, digit)
    if last > exp {
      end = last
    }
  }
  if line.get(end) is Some('e' | 'f') {
    end += 1
  }
  (end, "number")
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
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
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
    // reciprocal is the longest q keyword. Embeddings may retain an outer start.
    let style = if end > from &&
      end - from <= 10 &&
      keywords.contains(line.unsafe_view(start=from, end~).to_owned()) {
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
  @lexer.spans_from_code_units(line, pos => {
    self.read_code_unit(line, pos, pos, pos == 0)
  })
}

///|
/// Highlight an entire q source file using line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
