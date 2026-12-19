///|
/// Cypher as a `Mode[State]`.
///
/// Keywords are case-insensitive. Node labels and relationship types after
/// `:` are types, map keys before `:` and names after `.` are properties,
/// a name before `(` is a function (built in when Cypher defines it),
/// `$param` and other names are variables. The state is a `/* */` comment
/// or a string left open on an earlier line; both span lines.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("cypher", initial=Code, tokenize_line~)
}

///|
/// The Cypher mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next line starts.
#derive(Eq, Hash, Debug)
enum State {
  Code
  /// Inside a `/* */` comment.
  Comment
  /// Inside a string opened by this quote on an earlier line.
  Quoted(UInt16)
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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn is_keyword(lower : String) -> Bool {
  lower
  is ("match"
  | "optional"
  | "where"
  | "return"
  | "with"
  | "create"
  | "merge"
  | "delete"
  | "detach"
  | "set"
  | "remove"
  | "unwind"
  | "call"
  | "yield"
  | "order"
  | "by"
  | "skip"
  | "limit"
  | "asc"
  | "ascending"
  | "desc"
  | "descending"
  | "distinct"
  | "as"
  | "union"
  | "all"
  | "on"
  | "case"
  | "when"
  | "then"
  | "else"
  | "end"
  | "foreach"
  | "load"
  | "csv"
  | "from"
  | "headers"
  | "fieldterminator"
  | "using"
  | "periodic"
  | "commit"
  | "index"
  | "constraint"
  | "assert"
  | "is"
  | "unique"
  | "drop"
  | "exists"
  | "explain"
  | "profile"
  | "and"
  | "or"
  | "xor"
  | "not"
  | "in"
  | "starts"
  | "ends"
  | "contains"
  | "null"
  | "true"
  | "false"
  | "use"
  | "show"
  | "for"
  | "require"
  | "if")
}

///|
fn is_builtin(lower : String) -> Bool {
  lower
  is ("abs"
  | "acos"
  | "all"
  | "allshortestpaths"
  | "any"
  | "asin"
  | "atan"
  | "atan2"
  | "avg"
  | "ceil"
  | "coalesce"
  | "collect"
  | "cos"
  | "cot"
  | "count"
  | "date"
  | "datetime"
  | "degrees"
  | "duration"
  | "e"
  | "elementid"
  | "endnode"
  | "exists"
  | "exp"
  | "extract"
  | "filter"
  | "floor"
  | "haversin"
  | "head"
  | "id"
  | "isempty"
  | "keys"
  | "labels"
  | "last"
  | "left"
  | "length"
  | "localdatetime"
  | "localtime"
  | "log"
  | "log10"
  | "lower"
  | "ltrim"
  | "max"
  | "min"
  | "nodes"
  | "none"
  | "percentilecont"
  | "percentiledisc"
  | "pi"
  | "point"
  | "properties"
  | "radians"
  | "rand"
  | "randomuuid"
  | "range"
  | "reduce"
  | "relationships"
  | "replace"
  | "reverse"
  | "right"
  | "round"
  | "rtrim"
  | "shortestpath"
  | "sign"
  | "sin"
  | "single"
  | "size"
  | "split"
  | "sqrt"
  | "startnode"
  | "stdev"
  | "stdevp"
  | "substring"
  | "sum"
  | "tail"
  | "tan"
  | "time"
  | "timestamp"
  | "toboolean"
  | "tofloat"
  | "toint"
  | "tointeger"
  | "tolower"
  | "tostring"
  | "toupper"
  | "trim"
  | "type"
  | "upper")
}

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0x80
}

///|
fn is_name_char(c : UInt16) -> Bool {
  is_name_start(c) || c is ('0'..<='9')
}

///|
fn is_hex(c : UInt16?) -> Bool {
  c is Some('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
/// The tokens of a string from `at`, just after its opening `quote`, up to
/// and including the closing one. Returns where it ends and whether it
/// closed.
fn quoted(
  line : StringView,
  at : Int32,
  quote : UInt16,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let mut start = at
  let mut i = at
  while i < line.length() {
    let c = line[i]
    if c == '\\' {
      let mut n = if i + 1 < line.length() { 2 } else { 1 }
      if line.get(i + 1) == Some('u') &&
        is_hex(line.get(i + 2)) &&
        is_hex(line.get(i + 3)) &&
        is_hex(line.get(i + 4)) &&
        is_hex(line.get(i + 5)) {
        n = 6
      }
      sink.push(start, i, string)
      sink.push(i, i + n, escape)
      i += n
      start = i
    } else if c == quote {
      sink.push(start, i + 1, string)
      return (i + 1, true)
    } else {
      i += 1
    }
  }
  sink.push(start, line.length(), string)
  (line.length(), false)
}

///|
/// The end of a `/* */` comment from `at`, or `None` if it does not close
/// on this line.
fn comment_end(line : StringView, at : Int32) -> Int32? {
  let mut i = at
  while i + 1 < line.length() {
    if line[i] == '*' && line[i + 1] == '/' {
      return Some(i + 2)
    }
    i += 1
  }
  None
}

///|
/// The first position from `at` that is not a space or tab.
fn skip_spaces(line : StringView, at : Int32) -> Int32 {
  let mut i = at
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i
}

///|
/// What the previous token means for the next name.
priv enum Context {
  Other
  /// After `.`: a property.
  Dot
  /// After the `:` of a label, or `|`, `&` or `!` between labels: a type.
  Label
  /// After a label: `:`, `|`, `&` and `!` continue the label expression.
  Typed
  /// After a map key: its `:` starts no label.
  Key
  /// After `{` or `,`: a name followed by `:` is a map key.
  Item
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Comment =>
      match comment_end(line, 0) {
        Some(end) => {
          sink.push(0, end, comment)
          end
        }
        None => {
          sink.push(0, line.length(), comment)
          return Comment
        }
      }
    Quoted(quote) =>
      match quoted(line, 0, quote, sink) {
        (end, true) => end
        (_, false) => return state
      }
    Code => 0
  }
  // The open brackets of this line, two bits each: 1 `(`, 2 `[`, 3 `{`.
  let mut brackets = 0
  let mut context = Other
  for at = start, view = line[start:] {
    lexmatch view {
      re"^$" => break Code
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^//.*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest
      }
      (re"^/[*]", after=_) =>
        match comment_end(line, at + 2) {
          Some(end) => {
            sink.push(at, end, comment)
            continue end, line[end:]
          }
          None => {
            sink.push(at, line.length(), comment)
            break Comment
          }
        }
      (re"^[\"']", after=_) => {
        let quote = line[at]
        sink.push(at, at + 1, string)
        context = Other
        match quoted(line, at + 1, quote, sink) {
          (end, true) => continue end, line[end:]
          (_, false) => break Quoted(quote)
        }
      }
      (re"^\$(?:[a-zA-Z0-9_]+|`[^`]*`)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, variable)
        context = Other
        continue end, rest
      }
      (
        re"^(?:0x[0-9a-fA-F]+|0o[0-7]+|[0-9]+[.][0-9]+(?:[eE][+\-]?[0-9]+)?|[.][0-9]+(?:[eE][+\-]?[0-9]+)?|[0-9]+(?:[eE][+\-]?[0-9]+)?)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        context = Other
        continue end, rest
      }
      (re"^[(\[{]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        let kind = match line[at] {
          '(' => 1
          '[' => 2
          _ => 3
        }
        if brackets < 0x10000000 {
          brackets = brackets * 4 + kind
        }
        context = if kind == 3 { Item } else { Other }
        continue at + 1, rest
      }
      (re"^[)\]}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        brackets = brackets / 4
        context = Other
        continue at + 1, rest
      }
      (re"^,", after=rest) => {
        sink.push(at, at + 1, punctuation)
        context = Item
        continue at + 1, rest
      }
      (re"^;", after=rest) => {
        sink.push(at, at + 1, punctuation)
        context = Other
        continue at + 1, rest
      }
      (re"^:", after=rest) => {
        sink.push(at, at + 1, punctuation)
        context = if context is Key { Other } else { Label }
        continue at + 1, rest
      }
      (re"^[.][.]", after=rest) => {
        sink.push(at, at + 2, operator)
        context = Other
        continue at + 2, rest
      }
      (re"^[.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        context = Dot
        continue at + 1, rest
      }
      (re"^[|&!]", after=rest) => {
        // `!=` is not Cypher; `|`, `&` and `!` combine labels after `:`.
        sink.push(at, at + 1, operator)
        context = if context is (Label | Typed) { Label } else { Other }
        continue at + 1, rest
      }
      (re"^(?:->|<-|<>|<=|>=|=~|[+]=|[+*/%\^=<>\-])" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        context = Other
        continue end, rest
      }
      (re"^`[^`]*`" as s, after=rest) => {
        // A quoted name, as any other name but never a keyword.
        let end = at + s.length()
        context = name(line, at, end, None, context, brackets, sink)
        continue end, rest
      }
      _ =>
        if is_name_start(line[at]) {
          let mut end = at + 1
          while end < line.length() && is_name_char(line[end]) {
            end += 1
          }
          let lower = line[at:end].to_owned().to_lower()
          context = name(line, at, end, Some(lower), context, brackets, sink)
          continue end, line[end:]
        } else {
          continue at + 1, view[1:]
        }
    }
  }
}

///|
/// The tokens of the name at `at..end`, whose lowercase spelling is
/// `lower` unless it is quoted with backticks. Returns the context after it.
fn name(
  line : StringView,
  at : Int32,
  end : Int32,
  lower : String?,
  context : Context,
  brackets : Int32,
  sink : @syntax.TokenSink,
) -> Context {
  let next = skip_spaces(line, end)
  let call = next < line.length() && line[next] == '('
  let colon = next < line.length() &&
    line[next] == ':' &&
    line.get(next + 1) != Some(':')
  match context {
    Label => {
      sink.push(at, end, type_)
      return Typed
    }
    Dot => {
      sink.push(at, end, if call { function } else { property })
      return Other
    }
    _ => ()
  }
  if colon {
    // A map key, or a variable before a label as in `(n:Person)`. Keys
    // follow `{` or `,`, or a `:` with a space after it.
    let spaced = next + 1 >= line.length() || line[next + 1] is (' ' | '\t')
    let key = match brackets % 4 {
      3 => context is Item || spaced
      1 | 2 => false
      _ => spaced
    }
    if key {
      sink.push(at, end, property)
      return Key
    }
  }
  match lower {
    Some(word) if call && is_builtin(word) =>
      sink.push(at, end, builtin_function)
    Some(word) if is_keyword(word) => sink.push(at, end, keyword)
    _ => sink.push(at, end, if call { function } else { variable })
  }
  Other
}
