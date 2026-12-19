///|
/// troff, groff and man pages as a `Mode[Font]`.
///
/// A line that starts with `.` or `'` is a request or macro call: its name
/// is a keyword, and the arguments of the section macros (`.TH`, `.SH`,
/// `.SS`) are a heading. `\"` starts a comment. Escapes such as `\fB`,
/// `\(em` and `\*[name]` are escapes. A font escape changes the font of
/// the text after it, and the font holds until another font escape, across
/// lines: that font is the state. `.B` and `.I` set their arguments in
/// bold and italic.
pub fn mode() -> @syntax.Mode[Font] {
  @syntax.Mode::new("troff", initial=Roman, tokenize_line~)
}

///|
/// The troff mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The current font, set by `\f` escapes.
#derive(Eq, Hash, Debug)
enum Font {
  Roman
  Bold
  Italic
}

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let strong : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
fn Font::tag(self : Font) -> @syntax.Tag? {
  match self {
    Roman => None
    Bold => Some(strong)
    Italic => Some(emphasis)
  }
}

///|
fn min(a : Int32, b : Int32) -> Int32 {
  if a < b {
    a
  } else {
    b
  }
}

///|
/// The end of a `[name]` group at `at`, or of `count` characters.
fn name_end(line : StringView, at : Int32, count : Int32) -> Int32 {
  if at < line.length() && line[at] == '[' {
    match line[at:].find("]") {
      Some(close) => at + close + 1
      None => line.length()
    }
  } else if at < line.length() && line[at] == '(' {
    min(at + 3, line.length())
  } else {
    min(at + count, line.length())
  }
}

///|
/// The end of the escape whose backslash is at `at`, and the font it
/// selects, if it is a font escape.
fn escape_end(line : StringView, at : Int32) -> (Int32, Font?) {
  let n = line.length()
  guard at + 1 < n else { return (n, None) }
  let next = at + 2
  match line[at + 1] {
    'f' => {
      let end = name_end(line, next, 1)
      let font = match line[next:end] {
        "B" | "3" | "[B]" | "(BI" | "[BI]" => Some(Bold)
        "I" | "2" | "[I]" => Some(Italic)
        _ => Some(Roman)
      }
      (end, font)
    }
    '(' => (min(next + 2, n), None)
    '[' => (name_end(line, at + 1, 1), None)
    '*' | 'n' | 'g' | 'k' | 'F' | 'm' | 'M' | 'Y' | 'V' =>
      (name_end(line, next, 1), None)
    's' => {
      let mut end = next
      if end < n && line[end] is ('+' | '-') {
        end += 1
      }
      if end < n && line[end] == '\'' {
        // `\s'12'`: up to the closing quote.
        let mut close = end + 1
        while close < n && line[close] != '\'' {
          close += 1
        }
        return (min(close + 1, n), None)
      }
      if end < n && line[end] is ('[' | '(') {
        return (name_end(line, end, 1), None)
      }
      while end < n && line[end] is ('0'..<='9') {
        end += 1
      }
      (end, None)
    }
    'h'
    | 'v'
    | 'w'
    | 'l'
    | 'L'
    | 'o'
    | 'b'
    | 'x'
    | 'D'
    | 'X'
    | 'N'
    | 'R'
    | 'A'
    | 'Z'
    | 'C'
    | 'B'
    | 'S' =>
      // A delimited argument: `\h'1i'`.
      if next < n {
        let delimiter = line[next]
        let mut end = next + 1
        while end < n && line[end] != delimiter {
          end += 1
        }
        (min(end + 1, n), None)
      } else {
        (n, None)
      }
    _ => (next, None)
  }
}

///|
/// Text from `from` to the end of the line, with escapes, in `font`, or in
/// `plain` where the font is roman. Returns the font at the end.
fn text(
  line : StringView,
  from : Int32,
  font : Font,
  plain : @syntax.Tag?,
  sink : @syntax.TokenSink,
) -> Font {
  let mut font = font
  let mut i = from
  let mut run = from
  fn flush(end : Int32) {
    let tag = match font.tag() {
      Some(tag) => Some(tag)
      None => plain
    }
    if tag is Some(tag) {
      sink.push(run, end, tag)
    }
  }

  while i < line.length() {
    guard line[i] == '\\' else {
      i += 1
      continue
    }
    flush(i)
    if i + 1 < line.length() && line[i + 1] is ('"' | '#') {
      sink.push(i, line.length(), comment)
      return font
    }
    let (end, selected) = escape_end(line, i)
    sink.push(i, end, escape)
    if selected is Some(f) {
      font = f
    }
    i = end
    run = end
  }
  flush(line.length())
  font
}

///|
fn tokenize_line(
  line : StringView,
  font : Font,
  sink : @syntax.TokenSink,
) -> Font {
  guard line.length() > 0 && line[0] is ('.' | '\'') else {
    return text(line, 0, font, None, sink)
  }
  let mut start = 1
  while start < line.length() && line[start] is (' ' | '\t') {
    start += 1
  }
  if line[start:] is ['\\', '"' | '#', ..] {
    sink.push(0, line.length(), comment)
    return font
  }
  let mut end = start
  while end < line.length() && !(line[end] is (' ' | '\t' | '\\')) {
    end += 1
  }
  sink.push(0, end, keyword)
  let mut args = end
  while args < line.length() && line[args] is (' ' | '\t') {
    args += 1
  }
  match line[start:end] {
    "TH" | "SH" | "SS" => {
      ignore(text(line, args, Roman, Some(heading), sink))
      font
    }
    "B" => {
      ignore(text(line, args, Roman, Some(strong), sink))
      font
    }
    "I" => {
      ignore(text(line, args, Roman, Some(emphasis), sink))
      font
    }
    _ => text(line, args, font, None, sink)
  }
}
