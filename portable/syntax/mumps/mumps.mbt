///|
/// MUMPS (M) as a `Mode[Unit]`. A line is an optional label in the first
/// column, then commands separated by spaces; every construct ends with its
/// line.
///
/// Spaces are syntax in M: one space separates a command from its
/// arguments, and the next space ends the arguments. The mode follows that
/// to tell a command word (`set`, `s`) from a variable of the same name.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("mumps", initial=(), tokenize_line~)
}

///|
/// The MUMPS mode with its state erased.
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
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let function : @syntax.Tag = @syntax.Tag::new(Function)

///|
/// Where the next token falls in a line.
priv enum Position {
  /// Where a command word goes.
  Command
  /// Right after a command word.
  AfterCommand
  /// In a `:` postcondition.
  Postcondition
  /// In a command's arguments.
  Arguments
  /// In a label's formal parameters.
  Formals
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  let mut start = 0
  // A label starts in the first column.
  lexmatch line {
    (re"^[%A-Za-z0-9][A-Za-z0-9]*" as s, after=_) => {
      sink.push(0, s.length(), function.add(Declaration))
      start = s.length()
    }
    _ => ()
  }
  let mut position = if line[start:] is ['(', ..] { Formals } else { Command }
  // The leading spaces and the dots of a block level.
  if position is Command {
    let mut i = start
    while i < line.length() && line[i] is (' ' | '\t' | '.') {
      if line[i] == '.' {
        sink.push(i, i + 1, punctuation)
      }
      i += 1
    }
    start = i
  }
  for at = start, view = line[start:] {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]", after=rest) => {
        position = match position {
          AfterCommand | Postcondition => Arguments
          _ => Command
        }
        continue at + 1, rest
      }
      (re"^;.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^\"", after=_) => {
        // `""` inside a string is a quote.
        sink.push(at, at + 1, string)
        let end = for i = at + 1; i < line.length(); {
          if line[i] == '"' {
            if i + 1 < line.length() && line[i + 1] == '"' {
              sink.push(i, i + 2, escape)
              continue i + 2
            }
            sink.push(i, i + 1, string)
            break i + 1
          }
          sink.push(i, i + 1, string)
          continue i + 1
        } nobreak {
          line.length()
        }
        continue end, line[end:]
      }
      (re"^[0-9]*\.?[0-9]+(?:[eE][+\-]?[0-9]+)?" as s, after=rest) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (re"^\$\$[%A-Za-z][A-Za-z0-9]*" as s, after=rest) => {
        sink.push(at, at + s.length(), function)
        continue at + s.length(), rest
      }
      (re"^\$[%A-Za-z][A-Za-z0-9]*" as s, after=rest) => {
        // `$piece(` is an intrinsic function, `$io` a special variable.
        let tag = if rest is ['(', ..] {
          function.add(Builtin)
        } else {
          variable.add(Builtin)
        }
        sink.push(at, at + s.length(), tag)
        continue at + s.length(), rest
      }
      (re"^[%A-Za-z][A-Za-z0-9]*" as s, after=rest) => {
        let end = at + s.length()
        // A name after `@` is the operand of indirection.
        let indirect = at > 0 && line[at - 1] == '@'
        match position {
          Command if !indirect => {
            sink.push(at, end, keyword)
            position = AfterCommand
          }
          Formals => sink.push(at, end, variable.add(Declaration))
          _ => sink.push(at, end, variable)
        }
        continue end, rest
      }
      (re"^:", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position is AfterCommand {
          position = Postcondition
        }
        continue at + 1, rest
      }
      (re"^[(),.]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (
        re"^(?:'[=<>\[\]]|\]\]|\*\*|[<>]=|[+\-*/\\#_&!=<>'\[\]?@\^\|])" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), operator)
        continue at + s.length(), rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}
