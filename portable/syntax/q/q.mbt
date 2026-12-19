///|
/// q (kdb+) as a `Mode[State]`.
///
/// `/` starts a comment at the start of a line or after a blank; elsewhere
/// it is the `over` adverb. A line holding only `/` opens a block comment
/// that a line holding only `\` closes, and a lone `\` outside a block
/// comment ends the script: the rest of the file is a comment. Any other
/// `\` at the start of a line is a system command. Symbols (`` `name ``)
/// are constants, and dates, times and the typed number literals are
/// numbers. The state is what the next line continues: code, a block
/// comment, the commented tail of the file, or a string.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("q", initial=Code, tokenize_line~)
}

///|
/// The q mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// After a lone `/`, until a lone `\`.
  Block
  /// After a lone `\`: the rest of the file.
  Tail
  /// Inside a `"..."` string.
  Quoted
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let symbol : @syntax.Tag = variable.add(Readonly)

///|
let builtin_function : @syntax.Tag = @syntax.Tag::new(Function).add(Builtin)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
/// The q-sql and control words.
fn is_keyword(word : StringView) -> Bool {
  word
  is ("select"
  | "exec"
  | "update"
  | "delete"
  | "from"
  | "where"
  | "by"
  | "if"
  | "do"
  | "while")
}

///|
/// The built-in functions of the `.q` namespace.
let builtins : Set[String] = Set::from_array([
  "abs", "acos", "aj", "aj0", "ajf", "ajf0", "all", "and", "any", "asc", "asin",
  "asof", "atan", "attr", "avg", "avgs", "bin", "binr", "ceiling", "cols", "cor",
  "cos", "count", "cov", "cross", "csv", "cut", "deltas", "desc", "dev", "differ",
  "distinct", "div", "dsave", "each", "ej", "ema", "enlist", "eval", "except", "exit",
  "exp", "fby", "fills", "first", "fkeys", "flip", "floor", "get", "getenv", "group",
  "gtime", "hclose", "hcount", "hdel", "hopen", "hsym", "iasc", "idesc", "ij", "ijf",
  "in", "insert", "inter", "inv", "key", "keys", "last", "like", "lj", "ljf", "load",
  "log", "lower", "lsq", "ltime", "ltrim", "mavg", "max", "maxs", "mcount", "md5",
  "mdev", "med", "meta", "min", "mins", "mmax", "mmin", "mmu", "mod", "msum", "neg",
  "next", "not", "null", "or", "over", "parse", "peach", "pj", "prd", "prds", "prev",
  "prior", "rand", "rank", "ratios", "raze", "read0", "read1", "reciprocal", "reval",
  "reverse", "rload", "rotate", "rsave", "rtrim", "save", "scan", "scov", "sdev",
  "set", "setenv", "show", "signum", "sin", "sqrt", "ss", "ssr", "string", "sublist",
  "sum", "sums", "sv", "svar", "system", "tables", "tan", "til", "trim", "type",
  "uj", "ujf", "ungroup", "union", "upper", "upsert", "value", "var", "view", "views",
  "vs", "wavg", "within", "wj", "wj1", "wsum", "xasc", "xbar", "xcol", "xcols", "xdesc",
  "xexp", "xgroup", "xkey", "xlog", "xprev", "xrank",
])

///|
/// Whether `line` holds only `c` and trailing blanks.
fn lone(line : StringView, c : UInt16) -> Bool {
  // An index loop: `line.code_units().all(...)` costs time in the length
  // of the whole document the view slices, not of the line.
  guard line.length() > 0 && line[0] == c else { return false }
  for i in 1..<line.length() {
    if !(line[i] is (' ' | '\t')) {
      return false
    }
  }
  true
}

///|
/// The rest of a string from `at`, up to and including the closing quote.
/// Returns where it stops and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  for at = at {
    if at >= line.length() {
      break (at, false)
    }
    match line[at] {
      '"' => {
        sink.push(at, at + 1, string)
        break (at + 1, true)
      }
      '\\' => {
        let n = lexmatch line[at:] {
          (re"^\\(?:[0-7]{3}|.)" as s, after=_) => s.length()
          _ => 1
        }
        sink.push(at, at + n, escape)
        continue at + n
      }
      _ => {
        let mut end = at + 1
        while end < line.length() && !(line[end] is ('"' | '\\')) {
          end += 1
        }
        sink.push(at, end, string)
        continue end
      }
    }
  }
}

///|
/// The tag of a name at `at`, given what follows it.
fn name_tag(word : StringView, at : Int32, rest : StringView) -> @syntax.Tag {
  if is_keyword(word) {
    return keyword
  }
  if builtins.contains(word.to_owned()) {
    return builtin_function
  }
  // An assignment at the start of a line defines a global.
  if at == 0 {
    lexmatch rest {
      (re"^::?[ \t]*[{]", after=_) =>
        return @syntax.Tag::new(Function).add(Declaration)
      (re"^::?", after=_) => return variable.add(Declaration)
      _ => ()
    }
  }
  lexmatch word {
    // `.z.p`, `.Q.en` and the other system namespaces.
    (re"^\.[a-zA-Z](?:\.|$)", after=_) => variable.add(Builtin)
    _ => variable
  }
}

///|
fn code(line : StringView, at : Int32, sink : @syntax.TokenSink) -> State {
  for at = at, view = line[at:] {
    lexmatch view with longest {
      re"^$" => break Code
      (re"^[ \t]+/.*" as s, after=_) => {
        let blank = s.length() - s.trim_start().length()
        sink.push(at + blank, at + s.length(), comment)
        break Code
      }
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        match quoted(line, at + 1, sink) {
          (end, true) => continue end, line[end:]
          (_, false) => break Quoted
        }
      }
      (re"^`[a-zA-Z0-9_.:/]*" as s, after=rest) => {
        sink.push(at, at + s.length(), symbol)
        continue at + s.length(), rest
      }
      (
        re"^(?:[0-9]{4}\.[0-9]{2}\.[0-9]{2}(?:[DT](?:[0-9]{2}(?::[0-9]{2}(?::[0-9]{2}(?:\.[0-9]{1,9})?)?)?)?)?|[0-9]{4}\.[0-9]{2}m|[0-9]+D(?:[0-9]{2}(?::[0-9]{2}(?::[0-9]{2}(?:\.[0-9]{1,9})?)?)?)?|[0-9]{2}:[0-9]{2}(?::[0-9]{2}(?:\.[0-9]{1,9})?)?[tuv]?|[01]+b|0x[0-9a-fA-F]*|0[nNwW][hijefpmdznuvtcgs]?|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:e[+\-]?[0-9]+)?[hijefcpmdznuvt]?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (
        re"^\.?[a-zA-Z][a-zA-Z0-9_]*(?:\.[a-zA-Z][a-zA-Z0-9_]*)*" as w,
        after=rest,
      ) => {
        sink.push(at, at + w.length(), name_tag(w, at, rest))
        continue at + w.length(), rest
      }
      (re"^[(){}\[\];]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^[!#$%&*+,\-.:<=>?@\^_|~'/\\]", after=rest) => {
        sink.push(at, at + 1, operator)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  match state {
    Block => {
      sink.push(0, line.length(), comment)
      if lone(line, '\\') {
        Code
      } else {
        Block
      }
    }
    Tail => {
      sink.push(0, line.length(), comment)
      Tail
    }
    Quoted =>
      match quoted(line, 0, sink) {
        (end, true) => code(line, end, sink)
        (_, false) => Quoted
      }
    Code =>
      lexmatch line {
        (re"^/", after=_) => {
          sink.push(0, line.length(), comment)
          if lone(line, '/') {
            Block
          } else {
            Code
          }
        }
        (re"^\\[ \t]*$", after=_) => {
          sink.push(0, line.length(), comment)
          Tail
        }
        (re"^\\[a-zA-Z_0-9]*" as s, after=_) => {
          // A system command; its argument is plain text.
          sink.push(0, s.length(), meta)
          Code
        }
        _ => code(line, 0, sink)
      }
  }
}
