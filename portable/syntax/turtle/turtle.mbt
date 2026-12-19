///|
/// Turtle as a `Mode[State]`.
///
/// The scheme is shared with N-Triples and SPARQL: an IRI, written `<...>`
/// or as a prefixed name, is a link, except in predicate position, where it
/// is a property. The `prefix:` of a prefixed name is meta. `a` and the
/// directives are keywords, blank nodes are variables, literals are strings
/// with their escapes, a language tag is meta and `^^` is an operator.
///
/// The state is where the next term stands in its statement (subject,
/// predicate, object or a directive's arguments), how many collections are
/// open, and the quote of a `"""` or `'''` string left open on an earlier
/// line. Statements, collections and long strings all span lines.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new(
    "turtle",
    initial={ position: Subject, collections: 0, quote: None, },
    tokenize_line~,
  )
}

///|
/// The Turtle mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// Where the next term stands.
#derive(Eq, Hash, Debug)
priv enum Position {
  Subject
  Predicate
  Object
  /// After `@prefix`, `@base`, `PREFIX` or `BASE`.
  Directive
}

///|
/// The state at the start of a line.
#derive(Eq, Hash, Debug)
struct State {
  position : Position
  /// Open `(` collections.
  collections : Int32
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
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// The position after a term at `position`.
fn Position::next(self : Position) -> Position {
  match self {
    Subject => Predicate
    Predicate | Object => Object
    Directive => Directive
  }
}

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
    (re"^<[^<> \t\"]*>" as s, after=_) => {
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
/// Tag for a term at `position`.
fn iri_tag(position : Position) -> @syntax.Tag {
  if position is Predicate {
    property
  } else {
    link
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut position = state.position
  let mut collections = state.collections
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
      re"^$" => break { position, collections, quote: None, }
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#.*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest
      }
      (re"^<[^<> \t\"]*>" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, iri_tag(position))
        position = if position is Directive { Subject } else { position.next() }
        continue end, rest
      }
      (re"^\^\^", after=_) => {
        sink.push(at, at + 2, operator)
        let end = datatype(line, at + 2, sink)
        continue end, line[end:]
      }
      (re"^@(?:prefix|base)" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, keyword)
        position = Directive
        continue end, rest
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
          (_, false) => break { position, collections, quote: Some(quote), }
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
        re"^[+\-]?(?:[0-9]+[.][0-9]*[eE][+\-]?[0-9]+|[.]?[0-9]+[eE][+\-]?[0-9]+|[0-9]*[.][0-9]+|[0-9]+)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, number)
        position = position.next()
        continue end, rest
      }
      (re"^_:", after=_) => {
        let end = local_end(line, at + 2)
        sink.push(at, end, variable)
        position = position.next()
        continue end, line[end:]
      }
      (re"^[\[]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        position = Predicate
        continue at + 1, rest
      }
      (re"^[\]]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        // Only a blank node in subject position can be followed by a term.
        position = if collections > 0 { Object } else { Predicate }
        continue at + 1, rest
      }
      (re"^[(]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        collections += 1
        position = Object
        continue at + 1, rest
      }
      (re"^[)]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if collections > 0 {
          collections -= 1
        }
        position = if collections > 0 { Object } else { Predicate }
        continue at + 1, rest
      }
      (re"^;", after=rest) => {
        sink.push(at, at + 1, punctuation)
        position = Predicate
        continue at + 1, rest
      }
      (re"^,", after=rest) => {
        sink.push(at, at + 1, punctuation)
        position = Object
        continue at + 1, rest
      }
      (re"^[.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        position = Subject
        collections = 0
        continue at + 1, rest
      }
      _ => {
        if prefix_end(line, at) is Some(colon) {
          let tag = iri_tag(position)
          let end = if position is Directive {
            // The prefix being declared.
            sink.push(at, colon, meta)
            colon
          } else {
            prefixed_name(line, at, colon, tag, sink)
          }
          position = position.next()
          continue end, line[end:]
        }
        lexmatch view {
          (re"^[a-zA-Z]+" as s, after=rest) => {
            let end = at + s.length()
            match s {
              "a" if position is Predicate => {
                sink.push(at, end, keyword)
                position = Object
              }
              "true" | "false" => {
                sink.push(at, end, keyword)
                position = position.next()
              }
              _ =>
                if position is Subject &&
                  s.to_owned().to_lower() is ("prefix" | "base") {
                  sink.push(at, end, keyword)
                  position = Directive
                }
            }
            continue end, rest
          }
          (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
          _ => break { position, collections, quote: None, }
        }
      }
    }
  }
}
