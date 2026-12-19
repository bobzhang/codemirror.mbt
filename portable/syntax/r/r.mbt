///|
/// R as a `Mode[State]`. A string can span lines, and so can a raw string
/// such as `r"(...)"`, whose closing delimiter the state holds.
///
/// Within a line: a name assigned with `<-`, `<<-` or `=` at the top
/// level is a declaration (a function when `function` follows), the
/// parameters of `function(...)` are declarations, `name =` inside other
/// parentheses is a named argument, a name before `(` is a call, `pkg::`
/// is a qualifier and `x$name` and `x@name` are fields. `TRUE`, `NULL`,
/// `NA` and the other reserved constants are keywords, and `#'` is a
/// roxygen doc comment.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("r", initial=Code, tokenize_line~)
}

///|
/// The R mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a string opened by this quote.
  Text(Char)
  /// Inside a raw string closed by `bracket`, `dashes` dashes and `quote`,
  /// such as `)"` or `]--'`.
  Raw(bracket~ : Char, dashes~ : Int32, quote~ : Char)
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let attribute : @syntax.Tag = @syntax.Tag::new(Attribute)

///|
/// The length of the escape sequence at the start of `view`, a backslash.
fn escape_length(view : StringView) -> Int32 {
  lexmatch view with longest {
    (
      re"^\\(?:x[0-9a-fA-F]{1,2}|[0-7]{1,3}|u[{][0-9a-fA-F]{1,4}[}]|u[0-9a-fA-F]{1,4}|U[{][0-9a-fA-F]{1,8}[}]|U[0-9a-fA-F]{1,8})" as s,
      after=_,
    ) => s.length()
    (re"^\\." as s, after=_) => s.length()
    _ => 1
  }
}

///|
/// Scan a string from `at` up to `quote`. Returns where the code resumes
/// and whether it closed.
fn quoted(
  line : StringView,
  at : Int32,
  quote : Char,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let n = line.length()
  let mut i = at
  while i < n {
    if line[i] == '\\' {
      let size = escape_length(line[i:])
      sink.push(i, i + size, escape)
      i += size
      continue
    }
    sink.push(i, i + 1, string)
    i += 1
    if line[i - 1] == quote.to_int().to_uint16() {
      return (i, true)
    }
  }
  (n, false)
}

///|
/// The delimiter that closes a raw string, such as `]--'`.
fn closer(bracket : Char, dashes : Int32, quote : Char) -> String {
  let buffer = StringBuilder()
  buffer.write_char(bracket)
  for _ in 0..<dashes {
    buffer.write_char('-')
  }
  buffer.write_char(quote)
  buffer.to_string()
}

///|
/// Scan a raw string from `at` up to `close`.
fn raw(
  line : StringView,
  at : Int32,
  close : String,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  match line[at:].find(close) {
    Some(i) => {
      let end = at + i + close.length()
      sink.push(at, end, string)
      (end, true)
    }
    None => {
      sink.push(at, line.length(), string)
      (line.length(), false)
    }
  }
}

///|
fn builtin_function(word : StringView) -> Bool {
  word
  is ("c"
  | "list"
  | "vector"
  | "matrix"
  | "array"
  | "data.frame"
  | "factor"
  | "print"
  | "cat"
  | "paste"
  | "paste0"
  | "sprintf"
  | "format"
  | "message"
  | "warning"
  | "stop"
  | "return"
  | "invisible"
  | "library"
  | "require"
  | "length"
  | "nchar"
  | "names"
  | "seq"
  | "seq_len"
  | "seq_along"
  | "rep"
  | "rev"
  | "sort"
  | "order"
  | "unique"
  | "sum"
  | "mean"
  | "max"
  | "min"
  | "abs"
  | "sqrt"
  | "exp"
  | "log"
  | "round"
  | "is.null"
  | "is.na"
  | "identical"
  | "which"
  | "any"
  | "all"
  | "apply"
  | "lapply"
  | "sapply"
  | "vapply"
  | "mapply"
  | "Map"
  | "Reduce"
  | "Filter"
  | "do.call"
  | "unlist"
  | "head"
  | "tail"
  | "nrow"
  | "ncol"
  | "dim"
  | "rbind"
  | "cbind"
  | "structure"
  | "class"
  | "inherits"
  | "missing"
  | "on.exit"
  | "tryCatch"
  | "quote"
  | "bquote"
  | "eval"
  | "call"
  | "parse"
  | "deparse"
  | "substitute"
  | "match.arg"
  | "setNames")
}

///|
/// What follows a name past spaces.
priv enum Follow {
  Call
  /// `<-`, `<<-` or `=` and then `function`; `equals` for `=`.
  FunctionAssignment(equals~ : Bool)
  /// `<-`, `<<-` or `=`.
  Assignment
  /// A single `=`.
  Equals
  Other
}

///|
fn follow(rest : StringView) -> Follow {
  lexmatch rest with longest {
    (re"^[ \t]*\(", after=_) => Call
    (re"^[ \t]*<<?-[ \t]*(?:function|\\)[ \t]*\(", after=_) =>
      FunctionAssignment(equals=false)
    (re"^[ \t]*=[ \t]*(?:function|\\)[ \t]*\(", after=_) =>
      FunctionAssignment(equals=true)
    (re"^[ \t]*<<?-", after=_) => Assignment
    (re"^[ \t]*=[^=]", after=_) => Equals
    re"^[ \t]*=$" => Equals
    _ => Other
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Code => 0
    Text(quote) =>
      match quoted(line, 0, quote, sink) {
        (end, true) => end
        _ => return state
      }
    Raw(bracket~, dashes~, quote~) =>
      match raw(line, 0, closer(bracket, dashes, quote), sink) {
        (end, true) => end
        _ => return state
      }
  }
  // Parentheses open on this line, and the depth of a parameter list.
  let mut depth = 0
  let mut parameters : Int32? = None
  let mut function_keyword = false
  for at = start, view = line[start:] {
    let after_function = function_keyword
    function_keyword = false
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t\v\f]+" as s, after=rest) => {
        function_keyword = after_function
        continue at + s.length(), rest
      }
      (re"^#'.*", after=_) => {
        sink.push(at, line.length(), comment.add(Doc))
        break
      }
      (re"^#.*", after=_) => {
        sink.push(at, line.length(), comment)
        break
      }
      (re"^[rR][\"'](-*)[(\[{]" as s, after=_) => {
        let quote = if s[1] == '"' { '"' } else { '\'' }
        let dashes = s.length() - 3
        let bracket = match s[s.length() - 1] {
          '(' => ')'
          '[' => ']'
          _ => '}'
        }
        sink.push(at, at + s.length(), string)
        let close = closer(bracket, dashes, quote)
        let (end, closed) = raw(line, at + s.length(), close, sink)
        guard closed else { return Raw(bracket~, dashes~, quote~) }
        continue end, line[end:]
      }
      (re"^[\"']" as q, after=_) => {
        sink.push(at, at + 1, string)
        let quote = q
        let (end, closed) = quoted(line, at + 1, quote, sink)
        guard closed else { return Text(quote) }
        continue end, line[end:]
      }
      (re"^`[^`]*`" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, variable)
        continue end, rest
      }
      (
        re"^(?:0[xX][0-9a-fA-F]+|(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?)[Li]?" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        continue end, rest
      }
      (re"^(?:[a-zA-Z]|\.[a-zA-Z._])[a-zA-Z0-9._]*" as s, after=rest) => {
        let end = at + s.length()
        let tag = match s {
          "if"
          | "else"
          | "repeat"
          | "while"
          | "function"
          | "for"
          | "in"
          | "next"
          | "break"
          | "TRUE"
          | "FALSE"
          | "NULL"
          | "NA"
          | "NA_integer_"
          | "NA_real_"
          | "NA_complex_"
          | "NA_character_"
          | "Inf"
          | "NaN" => {
            function_keyword = s == "function"
            keyword
          }
          _ => {
            // `pkg::name`: a qualifier.
            if rest.has_prefix("::") {
              let size = if rest.has_prefix(":::") { 3 } else { 2 }
              sink.push(at, end + size, meta)
              continue end + size, rest[size:]
            }
            let field = at > 0 && line[at - 1] is ('$' | '@')
            match follow(rest) {
              Call =>
                if builtin_function(s) {
                  function.add(Builtin)
                } else {
                  function
                }
              _ if field => property
              _ if parameters is Some(p) && depth == p =>
                variable.add(Declaration)
              FunctionAssignment(_) if depth == 0 => function.add(Declaration)
              Assignment | Equals if depth == 0 => variable.add(Declaration)
              // A named argument, whose value may be a function.
              Equals | FunctionAssignment(equals=true) => attribute
              _ => variable
            }
          }
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^[(]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth += 1
        if after_function {
          parameters = Some(depth)
        }
        continue at + 1, rest
      }
      (re"^[)]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        depth -= 1
        if parameters is Some(p) && depth < p {
          parameters = None
        }
        continue at + 1, rest
      }
      (re"^\\", after=rest) => {
        // `\(x)` is a lambda.
        sink.push(at, at + 1, keyword)
        function_keyword = true
        continue at + 1, rest
      }
      (re"^%[^%]*%", after=rest) => {
        let end = at + view.length() - rest.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^(?:<<-|->>|<-|->|\|>|[+\-*/\^<>=!&|~?:$@]+)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
    }
  }
  Code
}
