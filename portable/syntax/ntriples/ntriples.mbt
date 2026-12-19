///|
/// N-Triples (and N-Quads) as a `Mode[Unit]`. Every statement is one line,
/// `subject predicate object [graph] .`, and no token crosses a line end,
/// so there is no state between lines.
///
/// The scheme is shared with Turtle and SPARQL: an IRI is a link, except
/// in predicate position, where it is a property. Blank nodes are
/// variables, literals are strings with their escapes, a language tag is
/// meta and `^^` is an operator before a datatype IRI, which is a link.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("ntriples", initial=(), tokenize_line~)
}

///|
/// The N-Triples mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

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
/// Whether `c` may appear in a blank node label: ASCII letters, digits,
/// `_`, `-`, `.` and anything outside ASCII.
fn is_label_char(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_' | '-' | '.') || c >= 0x80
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
    match line.get(at + 2 + i) {
      Some('0'..<='9' | 'a'..<='f' | 'A'..<='F') => ()
      _ => return 2
    }
  }
  2 + digits
}

///|
/// The tokens of a string literal from `at`, just after its opening `"`.
/// Returns where it ends; an unclosed string runs to the end of the line.
fn literal(line : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32 {
  let mut start = at
  let mut i = at
  while i < line.length() {
    match line[i] {
      '\\' => {
        let n = escape_length(line, i)
        sink.push(start, i, string)
        sink.push(i, i + n, escape)
        i += n
        start = i
      }
      '"' => {
        sink.push(start, i + 1, string)
        return i + 1
      }
      _ => i += 1
    }
  }
  sink.push(start, line.length(), string)
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  // Which term of the statement comes next: 1 is the predicate.
  let mut term = 0
  for at = 0, view = line {
    lexmatch view {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^#.*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, comment)
        continue end, rest
      }
      (re"^<[^<> \t\"]*>" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, if term == 1 { property } else { link })
        term += 1
        continue end, rest
      }
      (re"^\^\^<[^<> \t\"]*>" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, at + 2, operator)
        sink.push(at + 2, end, link)
        continue end, rest
      }
      (re"^\^\^", after=rest) => {
        sink.push(at, at + 2, operator)
        continue at + 2, rest
      }
      (re"^@[a-zA-Z]+(?:-[a-zA-Z0-9]+)*" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, meta)
        continue end, rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        let end = literal(line, at + 1, sink)
        term += 1
        continue end, line[end:]
      }
      (re"^_:", after=_) => {
        let mut end = at + 2
        while end < line.length() && is_label_char(line[end]) {
          end += 1
        }
        // A label never ends with `.`: that is the statement's end.
        while end > at + 2 && line[end - 1] == '.' {
          end -= 1
        }
        sink.push(at, end, variable)
        term += 1
        continue end, line[end:]
      }
      (re"^[.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        term = 0
        continue at + 1, rest
      }
      (re"^[^ \t<\"#.]+|^." as s, after=rest) => continue at + s.length(), rest
    }
  }
}
