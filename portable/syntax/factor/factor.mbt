///|
/// Factor as a `Mode[State]`. Words are separated by whitespace. A string,
/// a `USING:` list, the slots of a `TUPLE:`, a stack effect and a
/// `STRING:` block can all span lines; each is one state.
pub fn mode() -> @syntax.Mode[State] {
  @syntax.Mode::new("factor", initial=Code, tokenize_line~)
}

///|
/// The Factor mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// What the next line continues.
#derive(Eq, Hash, Debug)
pub enum State {
  /// Ordinary code.
  Code
  /// Vocabulary names after `USING:`, up to `;`.
  Vocabulary
  /// Slot names after a `TUPLE:` name, up to `;`. Within `{ ... }`,
  /// `position` is 1 before the slot name, 2 after it and 3 after
  /// `initial:`; it is 0 outside braces.
  Slots(position~ : Int32)
  /// A stack effect after `(`, up to `)`.
  Stack
  /// A `"` string. `slot` is where it leaves `Slots` when it closes, or -1
  /// when it returns to code.
  Text(slot~ : Int32)
  /// The lines of a `STRING:` definition, up to a line holding only `;`.
  StringBlock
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
let property : @syntax.Tag = @syntax.Tag::new(Property)

///|
/// What a parsing word does to the words after it, within its line.
priv enum Expect {
  Nothing
  /// The next word names a vocabulary (`IN:`, `USE:`).
  VocabularyName
  /// The next word is a defined word; `stack` says whether a stack effect
  /// may follow it.
  FunctionName(stack~ : Bool)
  /// The next word is a defined class; `slots` says whether slot names
  /// follow it.
  TypeName(slots~ : Bool)
  /// The next word is a defined symbol or constant.
  ConstantName
  /// After `CHAR:`: the next word is a character, whatever it spells.
  Character
  /// After `\` and `POSTPONE:`: the next word is quoted, whatever it spells.
  QuotedWord
  /// After `M:`: a class, then the generic word.
  MethodClass
  /// After the class of `M:`.
  MethodName
  /// After a word name that may be followed by a stack effect.
  MaybeStack
}

///|
/// The parsing words that define something, and what they define.
fn defining(word : StringView) -> Expect? {
  match word {
    "IN:" | "USE:" | "UNUSE:" | "QUALIFIED:" => Some(VocabularyName)
    ":"
    | "::"
    | "MACRO:"
    | "MACRO::"
    | "MEMO:"
    | "MEMO::"
    | "TYPED:"
    | "TYPED::"
    | "GENERIC:"
    | "HOOK:"
    | "SYNTAX:"
    | "DEFER:" => Some(FunctionName(stack=true))
    "GENERIC#:" | "C:" => Some(FunctionName(stack=false))
    "TUPLE:" | "ERROR:" => Some(TypeName(slots=true))
    "SINGLETON:" | "MIXIN:" | "UNION:" | "PREDICATE:" | "INTERSECTION:" =>
      Some(TypeName(slots=false))
    "SYMBOL:" | "CONSTANT:" => Some(ConstantName)
    "M:" | "M::" => Some(MethodClass)
    _ => None
  }
}

///|
/// Words that are keywords wherever they appear.
fn is_keyword(word : StringView) -> Bool {
  word
  is (";"
  | "t"
  | "f"
  | "if"
  | "when"
  | "unless"
  | "loop"
  | "while"
  | "until"
  | "do"
  | "cond"
  | "case"
  | "inline"
  | "foldable"
  | "flushable"
  | "recursive"
  | "delimiter"
  | "final"
  | "call-next-method"
  | "<PRIVATE"
  | "PRIVATE>"
  | "\\"
  | "POSTPONE:"
  | "INSTANCE:"
  | "SLOT:"
  | "FROM:"
  | "EXCLUDE:"
  | "RENAME:"
  | "CHAR:")
}

///|
fn is_number(word : StringView) -> Bool {
  lexmatch word {
    re"^-?0x[0-9a-fA-F,]+$" => true
    re"^-?0b[01,]+$" => true
    re"^-?0o[0-7,]+$" => true
    re"^[+\-]?[0-9][0-9,]*(?:/[0-9]+)?$" => true
    re"^[+\-]?[0-9]*\.[0-9]+(?:[eE][+\-]?[0-9]+)?$" => true
    re"^[+\-]?[0-9]+\.[0-9]*(?:[eE][+\-]?[0-9]+)?$" => true
    re"^[+\-]?[0-9]+[eE][+\-]?[0-9]+$" => true
    _ => false
  }
}

///|
/// The tag of a word no parsing word governs.
fn reference(word : StringView) -> @syntax.Tag {
  if is_keyword(word) {
    return keyword
  }
  if is_number(word) {
    return number
  }
  if word is ("[" | "]" | "{" | "}" | "[|" | "|]" | "'[" | "${") {
    return punctuation
  }
  // `H{`, `V{`, `T{`, `[let` and other words that open a literal.
  if word.length() > 1 && word[word.length() - 1] is ('[' | '{') {
    return punctuation
  }
  if word is ("+" | "-" | "*" | "/" | "<" | ">" | "=" | "<=" | ">=" | "mod") {
    return operator
  }
  // Slot accessors: `x>>` reads, `>>x` and `x<<` write, `change-x` updates.
  if word.length() > 2 &&
    (word.has_suffix(">>") || word.has_prefix(">>") || word.has_suffix("<<")) {
    return property
  }
  variable
}

///|
/// The end of the word at `from`: the next space, or a `"` that opens a
/// string.
fn word_end(line : StringView, from : Int32) -> Int32 {
  for i in from..<line.length() {
    if line[i] is (' ' | '\t') {
      return i
    }
    if line[i] == '"' {
      return i
    }
  }
  line.length()
}

///|
/// Tokenize string text from `at` up to and including its closing quote.
/// Returns where the string ends, or `None` when it runs past the line.
fn string_body(
  line : StringView,
  at : Int32,
  sink : @syntax.TokenSink,
) -> Int32? {
  for i = at; i < line.length(); {
    match line[i] {
      '"' => {
        sink.push(i, i + 1, string)
        return Some(i + 1)
      }
      '\\' if i + 1 < line.length() => {
        let end = lexmatch line[i:] {
          (re"^\\u[{][^}]*[}]" as s, after=_) => i + s.length()
          (re"^\\u[0-9a-fA-F]{1,6}" as s, after=_) => i + s.length()
          _ => i + 2
        }
        sink.push(i, end, escape)
        continue end
      }
      _ => {
        sink.push(i, i + 1, string)
        continue i + 1
      }
    }
  }
  None
}

///|
fn tokenize_line(
  line : StringView,
  state : State,
  sink : @syntax.TokenSink,
) -> State {
  let mut state = state
  let mut start = 0
  match state {
    StringBlock => {
      if line.trim(chars=" \t") == ";" {
        let at = line.length() - line.trim_start(chars=" \t").length()
        sink.push(at, at + 1, keyword)
        return Code
      }
      sink.push(0, line.length(), string)
      return StringBlock
    }
    Text(slot~) =>
      match string_body(line, 0, sink) {
        Some(end) => {
          start = end
          state = if slot < 0 { Code } else { Slots(position=slot) }
        }
        None => return Text(slot~)
      }
    _ => ()
  }
  let mut expect : Expect = Nothing
  // The position within `{ ... }` of `TUPLE:` slots, as in `Slots`.
  let mut slot = match state {
    Slots(position~) => position
    _ => 0
  }
  // Where a string leaves the slots: a value ends its `initial:`.
  fn after_string() -> Int32 {
    match state {
      Slots(_) => if slot == 3 { 2 } else { slot }
      _ => -1
    }
  }

  for at = start; at < line.length(); {
    if line[at] is (' ' | '\t') {
      continue at + 1
    }
    // A word quoted by `CHAR:`, `\` or `POSTPONE:` ends only at a space.
    if expect is (Character | QuotedWord) {
      let stop = for i in at..<line.length() {
        if line[i] is (' ' | '\t') {
          break i
        }
      } nobreak {
        line.length()
      }
      sink.push(at, stop, if expect is Character { string } else { function })
      expect = Nothing
      continue stop
    }
    let end = word_end(line, at)
    if end == at {
      // A string, perhaps after a prefix word such as `P` or `SBUF`.
      sink.push(at, at + 1, string)
      expect = Nothing
      match string_body(line, at + 1, sink) {
        Some(stop) => {
          if state is Slots(_) {
            slot = after_string()
          }
          continue stop
        }
        None => return Text(slot=after_string())
      }
    }
    let word = line[at:end]
    // Comments, inside a `USING:` list, slots or a stack effect too.
    if word is ("!" | "#!") && (end == line.length() || line[end] != '"') {
      sink.push(at, line.length(), comment)
      break
    }
    if end < line.length() && line[end] == '"' {
      // The prefix of a prefixed string: `P"`, `SBUF"`, `URL"`.
      sink.push(at, end, keyword)
      continue end
    }
    match state {
      Vocabulary => {
        if word == ";" {
          sink.push(at, end, keyword)
          state = Code
        } else {
          sink.push(at, end, meta)
        }
        continue end
      }
      Slots(_) => {
        if word == ";" {
          sink.push(at, end, keyword)
          state = Code
        } else if word == "{" {
          sink.push(at, end, punctuation)
          slot = 1
        } else if word == "}" {
          sink.push(at, end, punctuation)
          slot = 0
        } else if word is ("initial:" | "read-only") {
          sink.push(at, end, keyword)
          if word == "initial:" {
            slot = 3
          }
        } else {
          // `{ name class initial: value }`, or a bare slot name.
          let tag = match slot {
            0 | 1 => property
            2 => type_
            _ => reference(word)
          }
          sink.push(at, end, tag)
          slot = if slot == 1 { 2 } else if slot == 3 { 2 } else { slot }
        }
        continue end
      }
      Stack => {
        if word == ")" {
          sink.push(at, end, punctuation)
          state = Code
        } else if word == "--" {
          sink.push(at, end, operator)
        } else if word.has_suffix(":") {
          // A typed or quotation-valued stack entry: `x: integer`.
          sink.push(at, end - 1, variable)
          sink.push(end - 1, end, punctuation)
        } else {
          sink.push(at, end, variable)
        }
        continue end
      }
      _ => ()
    }
    match expect {
      VocabularyName => {
        sink.push(at, end, meta)
        expect = Nothing
        continue end
      }
      FunctionName(stack~) => {
        sink.push(at, end, function.add(Declaration))
        expect = if stack { MaybeStack } else { Nothing }
        continue end
      }
      TypeName(slots~) => {
        sink.push(at, end, type_.add(Declaration))
        expect = Nothing
        if slots {
          state = Slots(position=0)
          slot = 0
        }
        continue end
      }
      ConstantName => {
        sink.push(at, end, variable.add(Declaration).add(Readonly))
        expect = Nothing
        continue end
      }
      MethodClass => {
        sink.push(at, end, type_)
        expect = MethodName
        continue end
      }
      MethodName => {
        sink.push(at, end, function.add(Declaration))
        expect = Nothing
        continue end
      }
      MaybeStack if word == "(" => {
        sink.push(at, end, punctuation)
        expect = Nothing
        state = Stack
        continue end
      }
      _ => expect = Nothing
    }
    if word == "USING:" {
      sink.push(at, end, keyword)
      state = Vocabulary
      continue end
    }
    if word == "STRING:" {
      sink.push(at, end, keyword)
      // The name follows on this line; the text starts on the next.
      let name_at = for i in end..<line.length() {
        if !(line[i] is (' ' | '\t')) {
          break i
        }
      } nobreak {
        line.length()
      }
      let name_end = word_end(line, name_at)
      sink.push(name_at, name_end, variable.add(Declaration).add(Readonly))
      return StringBlock
    }
    if defining(word) is Some(next) {
      sink.push(at, end, keyword)
      expect = next
      continue end
    }
    sink.push(at, end, reference(word))
    if word == "CHAR:" {
      expect = Character
    } else if word is ("\\" | "POSTPONE:") {
      expect = QuotedWord
    }
    continue end
  }
  match state {
    Slots(_) => Slots(position=slot)
    _ => state
  }
}
