///|
/// Spreadsheet formulas (Excel, LibreOffice and the like) as a
/// `Mode[State]`. A formula lives on one line, so no token survives a line
/// end.
///
/// Within a line, a name before `(` is a built-in function, cell
/// references such as `A1` and `$C$3` are variables, a sheet before `!`
/// (`Sheet1!`, `'Sheet 1'!`) is a qualifier, and the column inside a
/// structured reference `Table[Column]` is a property.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("spreadsheet", initial=Formula, tokenize_line~)
}

///|
/// The state at a line start. A formula lives on one line, so there is
/// only one; the type is abstract so that could change.
#derive(Eq, Hash, Debug)
enum State {
  Formula
}

///|
/// The spreadsheet mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
let invalid : @syntax.Tag = @syntax.Tag::new(Invalid)

///|
let constant : @syntax.Tag = variable.add(Builtin).add(Readonly)

///|
/// Write a string or quoted sheet name opening at `start`, in which a
/// doubled quote stands for itself, and return its end.
fn quoted(
  line : StringView,
  start : Int32,
  tag : @syntax.Tag,
  sink : @syntax.TokenSink,
) -> Int32 {
  let quote = line[start]
  let mut run = start
  for i = start + 1; i < line.length(); {
    if line[i] == quote {
      if i + 1 < line.length() && line[i + 1] == quote {
        sink.push(run, i, tag)
        sink.push(i, i + 2, escape)
        run = i + 2
        continue i + 2
      }
      sink.push(run, i + 1, tag)
      return i + 1
    }
    continue i + 1
  }
  sink.push(run, line.length(), tag)
  line.length()
}

///|
/// Write the inside of a structured reference after `[` at `start` and
/// return where it ends, after `]`. `\]` and `']` escape a bracket.
fn structured(
  line : StringView,
  start : Int32,
  sink : @syntax.TokenSink,
) -> Int32 {
  sink.push(start, start + 1, punctuation)
  let mut run = start + 1
  for i = start + 1; i < line.length(); {
    match line[i] {
      '\\' | '\'' if i + 1 < line.length() => {
        sink.push(run, i, property)
        sink.push(i, i + 2, escape)
        run = i + 2
        continue i + 2
      }
      ']' => {
        sink.push(run, i, property)
        sink.push(i, i + 1, punctuation)
        return i + 1
      }
      _ => continue i + 1
    }
  }
  sink.push(run, line.length(), property)
  line.length()
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  for at = 0, view = line {
    lexmatch view {
      re"^$" => break state
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^\"", after=_) => {
        let end = quoted(line, at, string, sink)
        continue end, line[end:]
      }
      (re"^'", after=_) => {
        // A quoted sheet name: `'Sheet 1'!A1`.
        let end = quoted(line, at, meta, sink)
        continue end, line[end:]
      }
      (re"^\[", after=_) => {
        let end = structured(line, at, sink)
        continue end, line[end:]
      }
      (
        re"^#(?:NULL!|DIV/0!|VALUE!|REF!|NAME\?|NUM!|N/A|SPILL!|CALC!|GETTING_DATA)" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        sink.push(at, end, constant)
        continue end, rest
      }
      (
        re"^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+\-]?[0-9]+)?%?" as s,
        after=rest,
      ) => {
        let end = at + s.length()
        // `12abc` is no number and no name.
        let mut word = 0
        while word < rest.length() &&
              rest[word] is ('A'..<='Z' | 'a'..<='z' | '0'..<='9' | '_') {
          word += 1
        }
        if word > 0 {
          sink.push(at, end + word, invalid)
          continue end + word, rest[word:]
        }
        sink.push(at, end, number)
        continue end, rest
      }
      // A name, a cell, column or row reference (`A1`, `$C$3`, `$C`, `$4`),
      // a function or a sheet. The whole word decides which: `LOG10(` is a
      // function and `Q1_Sales!` a sheet.
      (re"^(?:\$?[A-Za-z_\\][A-Za-z0-9_.$]*|\$[0-9]+)" as s, after=rest) => {
        let end = at + s.length()
        let tag = match rest {
          ['(', ..] => function.add(Builtin)
          ['!', ..] => meta
          _ =>
            match s.to_upper() {
              "TRUE" | "FALSE" => keyword
              _ if s[0] == '\\' => escape
              _ => variable
            }
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^(?:<>|<=|>=|[+\-*/\^&=<>%:])" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        continue end, rest
      }
      (re"^[(){},;!@]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}
