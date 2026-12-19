///|
/// Solr (Lucene) query syntax as a `Mode[State]`.
///
/// A query is terms, `field:` prefixes, quoted phrases, ranges, groups and
/// boolean operators. A quoted phrase may span lines, which is the whole
/// of the state.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("solr", initial=Query, tokenize_line~)
}

///|
/// The Solr mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
#derive(Eq, Hash, Debug)
enum State {
  Query
  /// Inside a quoted phrase.
  Quoted
}

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let regexp : @syntax.Tag = @syntax.Tag::new(Regexp)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
/// The tag of a bare term.
fn term(word : StringView) -> @syntax.Tag {
  lexmatch word {
    re"^(?:AND|OR|NOT|TO)$" => operator
    re"^\*$" => operator
    re"^-?[0-9]+(?:\.[0-9]+)?$" => number
    _ => string
  }
}

///|
/// Push `word` at `at` with `tag`, and its backslash escapes as escapes.
fn push_word(
  sink : @syntax.TokenSink,
  at : Int32,
  word : StringView,
  tag : @syntax.Tag,
) -> Unit {
  let mut from = 0
  let mut i = 0
  while i < word.length() {
    if word[i] == '\\' && i + 1 < word.length() {
      sink.push(at + from, at + i, tag)
      sink.push(at + i, at + i + 2, escape)
      i += 2
      from = i
    } else {
      i += 1
    }
  }
  sink.push(at + from, at + word.length(), tag)
}

///|
/// The tokens of a quoted phrase from `at`, through the closing quote.
/// Returns where it ends, or `None` when it runs past the line.
fn phrase(line : StringView, at : Int32, sink : @syntax.TokenSink) -> Int32? {
  for at = at, view = line[at:] {
    lexmatch view {
      re"^$" => break None
      (re"^\\." as s, after=rest) => {
        sink.push(at, at + s.length(), escape)
        continue at + s.length(), rest
      }
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        break Some(at + 1)
      }
      (re"^[^\"\\]+|^." as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, string)
        continue end, rest
      }
    }
  }
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let start = match state {
    Quoted =>
      match phrase(line, 0, sink) {
        Some(end) => end
        None => return Quoted
      }
    Query => 0
  }
  for at = start, view = line[start:] {
    lexmatch view {
      re"^$" => break Query
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^\"", after=_) => {
        sink.push(at, at + 1, string)
        match phrase(line, at + 1, sink) {
          Some(end) => continue end, line[end:]
          None => break Quoted
        }
      }
      (re"^/(?:[^/\\]|\\.)*/" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, regexp)
        continue end, rest
      }
      (re"^(?:&&|\|\||[+\-!~^])", after=_) => {
        let size = if line[at] is ('&' | '|') { 2 } else { 1 }
        sink.push(at, at + size, operator)
        continue at + size, line[at + size:]
      }
      (re"^[()\[\]{}]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (
        re"^(?:[^ \t+\-!~^&|:()\[\]{}\"\\/]|\\.)(?:[^ \t~^&|:()\[\]{}\"\\/]|\\.)*" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        if rest is [':', ..] {
          // `*:*` matches every document.
          push_word(sink, at, s, if s == "*" { operator } else { property })
          sink.push(end, end + 1, punctuation)
          continue end + 1, rest[1:]
        }
        push_word(sink, at, s, term(s))
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        sink.push(at, end, punctuation)
        continue end, rest
      }
    }
  }
}
