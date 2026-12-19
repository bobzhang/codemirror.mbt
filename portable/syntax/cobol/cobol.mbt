///|
/// COBOL in fixed reference format as a `Mode[Unit]`. Columns 1–6 are the
/// sequence number area, column 7 the indicator, 8–72 the program text and
/// 73–80 the identification area; columns count tabs to stops of 8. Every
/// construct ends with its line: a literal continued on the next line opens
/// there again with a quote after the `-` indicator.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("cobol", initial=(), tokenize_line~)
}

///|
/// The COBOL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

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
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let type_ : @syntax.Tag = @syntax.Tag::new(Type)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// Figurative constants, uppercased.
fn is_figurative(word : String) -> Bool {
  word
  is ("ZERO"
  | "ZEROS"
  | "ZEROES"
  | "SPACE"
  | "SPACES"
  | "HIGH-VALUE"
  | "HIGH-VALUES"
  | "LOW-VALUE"
  | "LOW-VALUES"
  | "QUOTE"
  | "QUOTES"
  | "NULL"
  | "NULLS"
  | "TRUE"
  | "FALSE")
}

///|
/// The offset of the first character at or past visual `column`.
fn index_of_column(line : StringView, column : Int32) -> Int32 {
  let mut col = 0
  for i in 0..<line.length() {
    if col >= column {
      return i
    }
    col += if line[i] == '\t' { 8 - col % 8 } else { 1 }
  }
  line.length()
}

///|
/// What the next word means, from the words before it.
priv enum Expect {
  Nothing
  /// After `PIC` or `PICTURE` (and `IS`): a picture string.
  Picture
  /// After `PROGRAM-ID.` and the like: the name being defined.
  Name
  /// After a level number such as `01`: the data item being defined.
  DataName
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  let indicator = index_of_column(line, 6)
  let area_a = index_of_column(line, 7)
  let area_b = index_of_column(line, 11)
  let text_end = index_of_column(line, 72)
  push_unless_blank(line, 0, indicator, comment, sink)
  if indicator < area_a {
    match line[indicator] {
      '*' | '/' => {
        sink.push(indicator, line.length(), comment)
        return
      }
      '-' => sink.push(indicator, area_a, punctuation)
      'D' | 'd' => sink.push(indicator, area_a, meta)
      _ => ()
    }
  }
  let text = line[:text_end]
  // The first token of the program text.
  let mut first = area_a
  while first < text_end && line[first] is (' ' | '\t') {
    first += 1
  }
  let mut expect = Nothing
  for at = area_a, view = text[area_a:] {
    // The picture string after `PIC`, without a sentence-ending period.
    if expect is Picture {
      lexmatch view {
        (re"^[^ \t.,;]+(?:[.,][^ \t.,;]+)*" as s, after=rest) =>
          if s.to_owned().to_upper() != "IS" {
            sink.push(at, at + s.length(), type_)
            expect = Nothing
            continue at + s.length(), rest
          }
        _ => ()
      }
    }
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^\*>.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^[XxNnZzGg]?[\"']", after=_) => {
        let open = if line[at] is ('"' | '\'') { at } else { at + 1 }
        let quote = line[open]
        sink.push(at, open + 1, string)
        let end = for i = open + 1; i < text_end; {
          if line[i] == quote {
            if i + 1 < text_end && line[i + 1] == quote {
              sink.push(i, i + 2, escape)
              continue i + 2
            }
            sink.push(i, i + 1, string)
            break i + 1
          }
          sink.push(i, i + 1, string)
          continue i + 1
        } nobreak {
          text_end
        }
        expect = Nothing
        continue end, text[end:]
      }
      (re"^[+\-]?[0-9]*\.?[0-9]+(?:[Ee][+\-]?[0-9]+)?" as s, after=rest) => {
        // A level number opens a data description entry.
        if at == first && s.length() <= 2 && s is ['0'..<='9', ..] {
          expect = DataName
        }
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^[A-Za-z0-9][A-Za-z0-9_\-]*" as s, after=rest) => {
        let end = at + s.length()
        let word = s.to_owned().to_upper()
        let after = rest.trim_start(chars=" \t")
        match expect {
          Name => {
            sink.push(at, end, function.add(Declaration))
            expect = Nothing
            continue end, rest
          }
          DataName if !keywords.contains(word) => {
            sink.push(at, end, variable.add(Declaration))
            expect = Nothing
            continue end, rest
          }
          DataName => expect = Nothing
          Picture if word == "IS" => {
            sink.push(at, end, keyword)
            continue end, rest
          }
          _ => ()
        }
        if word is ("PIC" | "PICTURE") {
          sink.push(at, end, keyword)
          expect = Picture
        } else if is_figurative(word) {
          sink.push(at, end, constant)
        } else if keywords.contains(word) {
          sink.push(at, end, keyword)
          if word is ("PROGRAM-ID" | "FUNCTION-ID" | "CLASS-ID" | "METHOD-ID") {
            expect = Name
          }
        } else if at < area_b &&
          (after is ['.', ..] || after.has_prefix("SECTION")) {
          // A paragraph or section header starts in area A.
          sink.push(at, end, function.add(Declaration))
        } else {
          sink.push(at, end, variable)
        }
        continue end, rest
      }
      (re"^(?:\*\*|<=|>=|<>|[+\-*/=<>&])", after=rest) => {
        let size = if rest.length() + 2 == view.length() { 2 } else { 1 }
        sink.push(at, at + size, operator)
        continue at + size, rest
      }
      (re"^[.,;:()]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
  push_unless_blank(line, text_end, line.length(), comment, sink)
}

///|
/// Push `start..end` unless it holds only spaces and tabs.
fn push_unless_blank(
  line : StringView,
  start : Int32,
  end : Int32,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Unit {
  for i in start..<end {
    if !(line[i] is (' ' | '\t')) {
      sink.push(start, end, tag)
      return
    }
  }
}
