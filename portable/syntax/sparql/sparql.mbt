///|
/// SPARQL 1.1 queries and updates as a `Mode[State]`.
///
/// Terms follow the scheme shared with N-Triples and Turtle: an IRI,
/// written `<...>` or as a prefixed name, is a link, except in predicate
/// position, where it is a property; the `prefix:` of a prefixed name is
/// meta. `?x` and `$x` are variables, and so are blank nodes. Keywords are
/// case-insensitive; built-in functions such as `COUNT` and `STR` are
/// built-in functions, and a prefixed name called with `(` is a function.
///
/// The state follows the query's structure across lines: whether the next
/// term is in a clause (outside triple patterns), a triple's subject,
/// predicate or object, a `FILTER`, `BIND` or `HAVING` expression, or a
/// `VALUES` block; how deep the expression's parentheses and the `{ }`
/// groups are; which parentheses of a triple pattern are open; and the
/// quote of a `"""` or `'''` string left open on an earlier line.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "sparql",
    initial={ position: Clause, depth: 0, groups: 1, braces: 0, quote: None, },
    tokenize_line~,
  )
}

///|
/// The SPARQL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next term stands.
#derive(Eq, Hash, Debug)
priv enum Position {
  /// Outside triple patterns: the prologue, `SELECT`, solution modifiers.
  Clause
  Subject
  Predicate
  Object
  /// In a `FILTER`, `BIND` or `HAVING` expression.
  Expression
  /// In a `VALUES` block.
  Data
}

///|
/// The state at the start of a line.
#derive(Eq, Hash, Debug)
struct State {
  position : Position
  /// Open parentheses of the expression.
  depth : Int32
  /// The parentheses open in a triple pattern, one bit each from the
  /// lowest, under a leading 1: a 1 bit is a property path group, a 0 bit
  /// a collection.
  groups : Int32
  /// Open `{` groups.
  braces : Int32
  /// The quote of a long string left open, if any.
  quote : UInt16?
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
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let builtin_function : @syntax.Tag = function.add(Builtin)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// Whether `c` may appear in a name: ASCII letters, digits, `_`, `-` and
/// anything outside ASCII.
fn is_name_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-') || c >= 0x80
}

///|
fn is_hex(c : UInt16?) -> Bool {
  c is Some('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
/// The end of the prefix of a prefixed name at `from`, past its `:`, or
/// `None` when no prefixed name starts there.
fn prefix_end(line : StringView, from : Int32) -> Int32? {
  let mut end = from
  while end < line.length() && (is_name_char(line[end]) || line[end] == '.') {
    end += 1
  }
  if end < line.length() &&
    line[end] == ':' &&
    (end == from || line[end - 1] != '.') {
    Some(end + 1)
  } else {
    None
  }
}

///|
/// The end of the local part of a prefixed name, or of a blank node label,
/// at `from`. It never ends with `.`, which ends the statement.
fn local_end(line : StringView, from : Int32) -> Int32 {
  let mut end = from
  while end < line.length() {
    match line[end] {
      ':' | '.' => end += 1
      '%' if is_hex(line.get(end + 1)) && is_hex(line.get(end + 2)) => end += 3
      '\\' if end + 1 < line.length() &&
        "_~.-!$&'()*+,;=/?#@%".contains_code_unit(line[end + 1]) => end += 2
      c if is_name_char(c) => end += 1
      _ => break
    }
  }
  while end > from && line[end - 1] == '.' {
    end -= 1
  }
  end
}

///|
/// The length of the escape at `at`, which holds a backslash.
fn escape_length(line : StringView, at : Int32) -> Int32 {
  let digits = match line.get(at + 1) {
    Some('u') => 4
    Some('U') => 8
    Some(_) => return 2
    None => return 1
  }
  for i in 0..<digits {
    if !is_hex(line.get(at + 2 + i)) {
      return 2
    }
  }
  2 + digits
}

///|
/// The tokens of a string from `at`, just after its opening quote(s), up to
/// and including the closing ones. Returns where it ends and whether it
/// closed. A short string that does not close runs to the end of the line.
fn literal(
  line : StringView,
  at : Int32,
  quote : UInt16,
  long : Bool,
  sink : @syntax.TokenSink,
) -> (Int32, Bool) {
  let mut start = at
  let mut i = at
  while i < line.length() {
    let c = line[i]
    if c == '\\' {
      let n = escape_length(line, i)
      sink.push(start, i, string)
      sink.push(i, i + n, escape)
      i += n
      start = i
    } else if c == quote {
      if !long {
        sink.push(start, i + 1, string)
        return (i + 1, true)
      }
      // In a long string, the last three quotes of a run close it.
      let mut j = i
      while j < line.length() && line[j] == quote {
        j += 1
      }
      if j - i >= 3 {
        sink.push(start, j, string)
        return (j, true)
      }
      i = j
    } else {
      i += 1
    }
  }
  sink.push(start, line.length(), string)
  (line.length(), false)
}

///|
/// The tokens of a prefixed name from `at`, whose prefix ends at `colon`
/// (past the `:`), with its local part tagged `tag`. Returns its end.
fn prefixed_name(
  line : StringView,
  at : Int32,
  colon : Int32,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Int32 {
  let end = local_end(line, colon)
  sink.push(at, colon, meta)
  sink.push(colon, end, tag)
  end
}

///|
/// The tokens of the datatype after `^^`, at `at`. Returns its end.
fn datatype(line : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32 {
  lexmatch line[at:] {
    (re"^<[^<> \t\"{}|]*>" as s, after=_) => {
      sink.push(at, at + s.length(), link)
      at + s.length()
    }
    _ =>
      match prefix_end(line, at) {
        Some(colon) => prefixed_name(line, at, colon, link, sink)
        None => at
      }
  }
}

///|
/// What a keyword does to the position of the next term.
priv enum Effect {
  /// Starts or continues a clause: `SELECT`, `WHERE`, `ORDER`, `LIMIT`.
  ToClause
  /// Starts a group pattern: `OPTIONAL`, `MINUS`, `UNION`.
  ToSubject
  /// Starts an expression: `FILTER`, `BIND`, `HAVING`.
  ToExpression
  /// Starts a `VALUES` block.
  ToData
  /// Names a graph or service: `GRAPH`, `SERVICE`.
  ToGraph
  /// Is a term itself: `true`, `false`, `UNDEF`.
  Term
  /// Leaves the position alone: `AS`, `NOT`, `IN`, `EXISTS`.
  Stay
}

///|
/// The tag and effect of a word, lowercased, or `None` for a word that is
/// neither a keyword nor a built-in function.
fn word(lower : String) -> (@syntax.Tag, Effect)? {
  match lower {
    "select"
    | "construct"
    | "describe"
    | "ask"
    | "where"
    | "from"
    | "order"
    | "group"
    | "limit"
    | "offset"
    | "base"
    | "prefix"
    | "insert"
    | "delete"
    | "with"
    | "using"
    | "load"
    | "clear"
    | "drop"
    | "create"
    | "add"
    | "move"
    | "copy"
    | "into"
    | "to" => Some((keyword, ToClause))
    "optional" | "minus" | "union" => Some((keyword, ToSubject))
    "filter" | "bind" | "having" => Some((keyword, ToExpression))
    "values" => Some((keyword, ToData))
    "graph" | "service" => Some((keyword, ToGraph))
    "true" | "false" | "undef" | "a" => Some((keyword, Term))
    "distinct"
    | "reduced"
    | "named"
    | "by"
    | "asc"
    | "desc"
    | "as"
    | "not"
    | "in"
    | "exists"
    | "silent"
    | "data"
    | "default"
    | "all"
    | "separator" => Some((keyword, Stay))
    "str"
    | "lang"
    | "langmatches"
    | "datatype"
    | "bound"
    | "sameterm"
    | "isiri"
    | "isuri"
    | "iri"
    | "uri"
    | "bnode"
    | "count"
    | "sum"
    | "min"
    | "max"
    | "avg"
    | "sample"
    | "group_concat"
    | "rand"
    | "abs"
    | "ceil"
    | "floor"
    | "round"
    | "concat"
    | "substr"
    | "strlen"
    | "replace"
    | "ucase"
    | "lcase"
    | "encode_for_uri"
    | "contains"
    | "strstarts"
    | "strends"
    | "strbefore"
    | "strafter"
    | "year"
    | "month"
    | "day"
    | "hours"
    | "minutes"
    | "seconds"
    | "timezone"
    | "tz"
    | "now"
    | "uuid"
    | "struuid"
    | "md5"
    | "sha1"
    | "sha256"
    | "sha384"
    | "sha512"
    | "coalesce"
    | "if"
    | "strlang"
    | "strdt"
    | "isnumeric"
    | "regex"
    | "isblank"
    | "isliteral" => Some((builtin_function, Stay))
    _ => None
  }
}

///|
/// The position after a term at `position`.
fn Position::next(self : Position) -> Position {
  match self {
    Subject => Predicate
    Predicate | Object => Object
    other => other
  }
}

///|
/// Whether `position` is within a triple pattern.
fn Position::in_triples(self : Position) -> Bool {
  self is (Subject | Predicate | Object)
}

///|
/// The tag of an IRI at `position`.
fn iri_tag(position : Position) -> @syntax.Tag {
  if position is Predicate {
    property
  } else {
    link
  }
}

///|
/// Whether the next code after `at` on the line is `(`.
fn before_paren(line : StringView, at : Int32) -> Bool {
  let mut i = at
  while i < line.length() && line[i] is (' ' | '\t') {
    i += 1
  }
  i < line.length() && line[i] == '('
}

///|
/// Push `bit` on the bit stack `groups`, which stops growing at 29 levels.
fn push(groups : Int32, bit : Int32) -> Int32 {
  if groups >= 0x20000000 {
    groups
  } else {
    groups * 2 + bit
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut position = state.position
  let mut depth = state.depth
  let mut groups = state.groups
  let mut braces = state.braces
  // Where a finished expression or a closed group leaves the next term.
  fn outside(braces : Int32) -> Position {
    if braces > 0 {
      Subject
    } else {
      Clause
    }
  }

  let start = match state.quote {
    Some(quote) =>
      match literal(line, 0, quote, true, sink) {
        (end, true) => end
        (_, false) => return state
      }
    None => 0
  }
  for at = start, view = line[start:] {
    lexmatch view {
      re"^$" => break { position, depth, groups, braces, quote: None, }
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#.*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest
      }
      (re"^<[^<> \t\"{}|]*>" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, iri_tag(position))
        position = position.next()
        continue end, rest
      }
      (re"^\^\^", after=_) => {
        sink.push(at, at + 2, operator)
        let end = datatype(line, at + 2, sink)
        continue end, line[end:]
      }
      (re"^@[a-zA-Z]+(?:-[a-zA-Z0-9]+)*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (re"^(?:\"\"\"|''')", after=_) => {
        let quote = line[at]
        sink.push(at, at + 3, string)
        position = position.next()
        match literal(line, at + 3, quote, true, sink) {
          (end, true) => continue end, line[end:]
          (_, false) =>
            break { position, depth, groups, braces, quote: Some(quote), }
        }
      }
      (re"^[\"']", after=_) => {
        let quote = line[at]
        sink.push(at, at + 1, string)
        let (end, _) = literal(line, at + 1, quote, false, sink)
        position = position.next()
        continue end, line[end:]
      }
      (
        re"^(?:[0-9]+[.][0-9]*[eE][+\-]?[0-9]+|[.]?[0-9]+[eE][+\-]?[0-9]+|[0-9]*[.][0-9]+|[0-9]+)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        position = position.next()
        continue end, rest
      }
      (re"^[?$][a-zA-Z0-9_]", after=_) => {
        let mut end = at + 1
        while end < line.length() && is_name_char(line[end]) && line[end] != '-' {
          end += 1
        }
        sink.push(at, end, variable)
        position = position.next()
        continue end, line[end:]
      }
      (re"^_:", after=_) => {
        let end = local_end(line, at + 2)
        sink.push(at, end, variable)
        position = position.next()
        continue end, line[end:]
      }
      (re"^[{]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        braces += 1
        if !(position is Data) {
          position = Subject
        }
        groups = 1
        continue at + 1, rest
      }
      (re"^[}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if braces > 0 {
          braces -= 1
        }
        position = outside(braces)
        groups = 1
        continue at + 1, rest
      }
      (re"^[(]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        match position {
          Expression => depth += 1
          // A property path group, or a collection.
          Predicate => groups = push(groups, 1)
          Subject | Object => {
            groups = push(groups, 0)
            position = Object
          }
          Clause | Data => ()
        }
        continue at + 1, rest
      }
      (re"^[)]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position is Expression {
          depth -= 1
          if depth <= 0 {
            depth = 0
            position = outside(braces)
          }
        } else if position.in_triples() && groups > 1 {
          let path = groups % 2 == 1
          groups = groups / 2
          position = if path || groups > 1 { Object } else { Predicate }
        }
        continue at + 1, rest
      }
      (re"^[\[]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position.in_triples() {
          position = Predicate
        }
        continue at + 1, rest
      }
      (re"^[\]]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        // Only a blank node in subject position can be followed by a term.
        if position.in_triples() {
          position = if groups > 1 { Object } else { Predicate }
        }
        continue at + 1, rest
      }
      (re"^;", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position.in_triples() {
          position = Predicate
        }
        continue at + 1, rest
      }
      (re"^,", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position.in_triples() {
          position = Object
        }
        continue at + 1, rest
      }
      (re"^[.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position.in_triples() {
          position = Subject
          groups = 1
        }
        continue at + 1, rest
      }
      (re"^(?:&&|[|][|]|!=|<=|>=|[/|])" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        // A path step: the next term is a predicate again.
        if s.length() == 1 && position is Object {
          position = Predicate
        }
        continue end, rest
      }
      (re"^[=<>+*!\^?\-]", after=rest) => {
        sink.push(at, at + 1, operator)
        continue at + 1, rest
      }
      _ => {
        if prefix_end(line, at) is Some(colon) {
          let end = local_end(line, colon)
          let call = !position.in_triples() && before_paren(line, end)
          sink.push(at, colon, meta)
          sink.push(colon, end, if call { function } else { iri_tag(position) })
          if !call {
            position = position.next()
          }
          continue end, line[end:]
        }
        lexmatch view {
          (re"^[a-zA-Z_][a-zA-Z0-9_]*" as s, after=rest) => {
            let end = at + s.length()
            if word(s.to_owned().to_lower()) is Some((tag, effect)) {
              sink.push(at, end, tag)
              match effect {
                ToClause => position = Clause
                ToSubject => position = Subject
                ToExpression => {
                  position = Expression
                  depth = 0
                }
                ToData => position = Data
                ToGraph => position = Object
                Term => position = position.next()
                Stay => ()
              }
            }
            continue end, rest
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
          _ => break { position, depth, groups, braces, quote: None, }
        }
      }
    }
  }
}
