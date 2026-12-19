///|
/// The GNU assembler's target, which sets its comment character, its
/// immediate prefix and its register names.
pub(all) enum Architecture {
  /// x86 in AT&T syntax: `#` comments, `$` immediates, `%` registers.
  X86
  /// 32-bit ARM: `@` comments, `#` immediates, bare register names.
  Arm
}

///|
/// The GNU assembler as a `Mode[Bool]`: the state says whether a `/* */`
/// comment is open. Nothing else spans lines. `architecture` is part of the
/// mode, as CodeMirror's `architecture` option was.
pub fn mode(architecture~ : Architecture = X86) -> @syntax.Mode[Bool] {
  let name = match architecture {
    X86 => "gas"
    Arm => "gas-arm"
  }
  @syntax.Mode::new(name, initial=false, tokenize_line=(line, state, sink) => {
    tokenize_line(architecture, line, state, sink)
  })
}

///|
/// The x86 GNU assembler mode with its state erased.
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
let register : @syntax.Tag = variable.add(Builtin)

///|
let label : @syntax.Tag = variable.add(Declaration)

///|
/// ARM's register names, lowercased.
fn is_arm_register(word : String) -> Bool {
  lexmatch word {
    re"^(?:r(?:[0-9]|1[0-5])|sp|lr|pc|fp|ip|sl|a[1-4]|v[1-8]|apsr|cpsr|spsr)$" =>
      true
    re"^[sd](?:[0-9]|[12][0-9]|3[01])$" => true
    re"^q(?:[0-9]|1[0-5])$" => true
    _ => false
  }
}

///|
/// Tokenize a `/* */` comment body from `at`. Returns where it closed.
fn block_comment(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  for i in at..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      sink.push(at, i + 2, comment)
      return Some(i + 2)
    }
  }
  sink.push(at, line.length(), comment)
  None
}

///|
fn tokenize_line(
  architecture : Architecture,
  line : StringView,
  in_comment : Bool,
  sink : @syntax.TokenSink,
) -> Bool {
  let line_comment : Char = match architecture {
    X86 => '#'
    Arm => '@'
  }
  let mut start = 0
  if in_comment {
    match block_comment(line, 0, sink) {
      Some(end) => start = end
      None => return true
    }
  }
  // At the start of a statement, a name is a label, a symbol being set, or
  // an instruction; later names are operands.
  let mut statement = true
  for at = start, view = line[start:] {
    // Before the operator rule, which would take `/*/` as one operator.
    // The closer is searched after `/*`, so `/*/` stays open.
    if view is ['/', '*', ..] {
      sink.push(at, at + 2, comment)
      match block_comment(line, at + 2, sink) {
        Some(end) => continue end, line[end:]
        None => return true
      }
    }
    if view is [c, ..] && c == line_comment {
      sink.push(at, line.length(), comment)
      break
    }
    if architecture is X86 {
      lexmatch view {
        (re"^%[A-Za-z][A-Za-z0-9]*" as s, after=rest) => {
          let end = at + s.length()
          sink.push(at, end, register)
          statement = false
          continue end, rest
        }
        _ => ()
      }
    }
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^\"(?:[^\"\\]|\\.)*\"?" as s, after=rest) => {
        let end = at + s.length()
        let mut from = at
        for i = at; i < end; {
          if line[i] == '\\' && i + 1 < end {
            sink.push(from, i, string)
            sink.push(i, i + 2, escape)
            from = i + 2
            continue i + 2
          }
          continue i + 1
        }
        sink.push(from, end, string)
        statement = false
        continue end, rest
      }
      (re"^;", after=rest) => {
        sink.push(at, at + 1, punctuation)
        statement = true
        continue at + 1, rest
      }
      (
        re"^(?:#[+\-]?)?(?:0[xX][0-9a-fA-F]+|0[bB][01]+|0[fFdD][+\-]?[0-9.]+(?:[eE][+\-]?[0-9]+)?|[0-9]+[fb]?)" as s,
        after=rest,
      ) => {
        // `#` starts an immediate only on ARM; on x86 it was a comment.
        let end = at + s.length()
        sink.push(at, end, number)
        statement = false
        continue end, rest
      }
      (re"^'(?:\\.|[^\\])'?" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, number)
        statement = false
        continue end, rest
      }
      (re"^[.A-Za-z_][A-Za-z0-9_$.@]*" as s, after=_) => {
        // On ARM, `@` starts a comment even right after a name.
        let s = match (architecture, s.find("@")) {
          (Arm, Some(i)) => s[:i]
          _ => s
        }
        let rest = view[s.length():]
        let end = at + s.length()
        let trimmed = rest.trim_start(chars=" \t")
        if statement && rest is [':', ..] {
          sink.push(at, end, label)
          sink.push(end, end + 1, punctuation)
          continue end + 1, rest[1:]
        }
        if statement && trimmed is ['=', ..] && !(trimmed is [_, '=', ..]) {
          sink.push(at, end, label)
        } else if statement && s is ['.', ..] {
          sink.push(at, end, meta)
        } else if statement {
          sink.push(at, end, keyword)
        } else if architecture is Arm &&
          is_arm_register(s.to_owned().to_lower()) {
          sink.push(at, end, register)
        } else {
          sink.push(at, end, variable)
        }
        statement = false
        continue end, rest
      }
      (re"^[,()\[\]{}:!]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        statement = false
        continue at + 1, rest
      }
      (re"^[+\-*/%&\|^~<>=$]+" as s, after=rest) => {
        let end = at + s.length()
        sink.push(at, end, operator)
        statement = false
        continue end, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        statement = false
        continue end, rest
      }
    }
  }
  false
}
