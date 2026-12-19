///|
/// Java properties and INI files as a `Mode[Bool]`.
///
/// A line is a comment (`#`, `!` or `;` first), a `[section]` header, or an
/// entry: a key, a `=` or `:` separator, and a value. A value that ends in an
/// odd number of backslashes continues on the next line; the state is
/// whether the line being started continues a value.
pub fn mode() -> @syntax.Mode[Bool] {
  @syntax.Mode::new("properties", initial=false, tokenize_line~)
}

///|
/// The properties mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t' || c == '\u{c}'
}

///|
fn skip_spaces(line : StringView, from : Int32) -> Int32 {
  let mut i = from
  while i < line.length() && is_space(line[i]) {
    i += 1
  }
  i
}

///|
fn tokenize_line(
  line : StringView,
  continued : Bool,
  sink : @syntax.TokenSink,
) -> Bool {
  let start = skip_spaces(line, 0)
  if continued {
    return value(line, start, sink)
  }
  guard start < line.length() else { return false }
  match line[start] {
    '#' | '!' | ';' => {
      sink.push(start, line.length(), comment)
      false
    }
    '[' => {
      section(line, start, sink)
      false
    }
    _ => entry(line, start, sink)
  }
}

///|
/// `[name]`, then an optional comment.
fn section(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Unit {
  sink.push(start, start + 1, punctuation)
  let mut i = start + 1
  while i < line.length() && line[i] != ']' {
    i += 1
  }
  sink.push(start + 1, i, heading)
  guard i < line.length() else { return }
  sink.push(i, i + 1, punctuation)
  let rest = skip_spaces(line, i + 1)
  if rest < line.length() && line[rest] is ('#' | ';') {
    sink.push(rest, line.length(), comment)
  }
}

///|
/// `key = value`. The key runs to the first unescaped `=` or `:`; spaces
/// before the separator are not part of it.
fn entry(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Bool {
  let mut i = start
  let mut key_end = start
  while i < line.length() {
    match line[i] {
      '=' | ':' => break
      '\\' => {
        i = (i + 2).min(line.length())
        key_end = i
        continue
      }
      c => {
        i += 1
        if !is_space(c) {
          key_end = i
        }
      }
    }
  }
  sink.push(start, key_end, property)
  guard i < line.length() else { return false }
  sink.push(i, i + 1, if line[i] == '=' { operator } else { punctuation })
  value(line, skip_spaces(line, i + 1), sink)
}

///|
/// A value from `start` to the end of the line, with its escapes. Returns
/// whether it continues on the next line.
fn value(line : StringView, start : Int32, sink : @syntax.TokenSink) -> Bool {
  let n = line.length()
  let mut i = start
  let mut run = start
  while i < n {
    guard line[i] == '\\' else {
      i += 1
      continue
    }
    sink.push(run, i, string)
    if i + 1 == n {
      // A final backslash joins the next line.
      sink.push(i, n, escape)
      return true
    }
    let end = match line[i + 1] {
      'u' => {
        let mut j = i + 2
        while j < n &&
              j < i + 6 &&
              line[j] is ('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
          j += 1
        }
        j
      }
      _ => i + 2
    }
    sink.push(i, end, escape)
    i = end
    run = end
  }
  sink.push(run, n, string)
  false
}
