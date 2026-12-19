///|
/// Z80 assembly as a `Mode[Unit]`, or eZ80 with `ez80=true`, which adds
/// mnemonic suffixes such as `ld.sil` and the `mb` register. Every statement
/// ends with its line.
///
/// A name in the first column is a label. The first word of a statement is
/// its mnemonic or an assembler directive, and the words after it are
/// operands: registers, condition codes, numbers and symbols.
pub fn mode(ez80~ : Bool = false) -> @syntax.Mode[Unit] {
  let name = if ez80 { "ez80" } else { "z80" }
  @syntax.Mode::new(name, initial=(), tokenize_line=(line, _, sink) => {
    tokenize_line(ez80, line, sink)
  })
}

///|
/// The Z80 mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
/// The eZ80 mode with its state erased.
pub let ez80_tokenizer : @syntax.Tokenizer = mode(ez80=true).tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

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
let declaration : @syntax.Tag = variable.add(Declaration)

///|
/// Assembler directives written without a `.` or `#`, lowercased.
fn is_directive(word : StringView) -> Bool {
  word
  is ("db"
  | "dw"
  | "dl"
  | "ds"
  | "dm"
  | "defb"
  | "defw"
  | "defl"
  | "defs"
  | "defm"
  | "org"
  | "equ"
  | "end"
  | "include"
  | "incbin"
  | "if"
  | "ifdef"
  | "ifndef"
  | "else"
  | "endif"
  | "macro"
  | "endm"
  | "rept"
  | "endr"
  | "section"
  | "assume"
  | "align"
  | "public"
  | "extern"
  | "xdef"
  | "xref")
}

///|
fn is_register(word : StringView, ez80 : Bool) -> Bool {
  match word {
    "a"
    | "b"
    | "c"
    | "d"
    | "e"
    | "h"
    | "l"
    | "i"
    | "r"
    | "af"
    | "af'"
    | "bc"
    | "de"
    | "hl"
    | "ix"
    | "iy"
    | "sp"
    | "pc"
    | "ixh"
    | "ixl"
    | "iyh"
    | "iyl"
    | "hx"
    | "lx"
    | "hy"
    | "ly" => true
    "mb" => ez80
    _ => false
  }
}

///|
fn is_condition(word : StringView) -> Bool {
  word is ("z" | "nz" | "c" | "nc" | "p" | "m" | "po" | "pe")
}

///|
/// Mnemonics whose first operand may be a condition code.
fn takes_condition(word : StringView) -> Bool {
  word is ("jp" | "jr" | "call" | "ret")
}

///|
/// Where the next word falls in the statement.
priv enum Position {
  /// At the line start, where a name is a label.
  LineStart
  /// After the label, where a name is the mnemonic.
  Mnemonic
  /// After a directive that names a symbol (`#define`, `equ` labels).
  Defined
  /// Among the operands; `condition` says a condition code may come next.
  Operand(condition~ : Bool)
}

///|
fn tokenize_line(
  ez80 : Bool,
  line : StringView,
  sink : @syntax.TokenSink,
) -> Unit {
  let mut position = LineStart
  for at = 0, view = line {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => {
        if position is LineStart {
          position = Mnemonic
        }
        continue at + s.length(), rest
      }
      (re"^;.*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^\"(?:[^\"\\]|\\.)*\"?" as s, after=rest) => {
        sink.push(at, at + s.length(), string)
        continue at + s.length(), rest
      }
      // A character constant is a number.
      (re"^'(?:\\.|[^'\\])'" as s, after=rest) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      (
        re"^(?:\$[0-9a-fA-F]+|%[01]+|0[xX][0-9a-fA-F]+|0[bB][01]+|[0-9][0-9a-fA-F]*[hH]|[01]+[bB]|[0-7]+[oOqQ]|[0-9]+[dD]?)" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        position = Operand(condition=false)
        continue at + s.length(), rest
      }
      // Directives: `.org`, `#define`.
      (re"^[.#][A-Za-z_][A-Za-z0-9_]*" as s, after=rest) => {
        sink.push(at, at + s.length(), meta)
        position = if s.to_lower() is ("#define" | "#undef" | ".equ" | ".set") {
          Defined
        } else {
          Operand(condition=false)
        }
        continue at + s.length(), rest
      }
      (re"^[A-Za-z_][A-Za-z0-9_]*(?:'|\.[A-Za-z]+)?" as s, after=rest) => {
        let end = at + s.length()
        let suffixed = s.contains(".")
        if suffixed && !ez80 {
          // Only eZ80 has suffixes: read the name alone.
          let size = s.find(".").unwrap()
          sink.push(at, at + size, variable)
          continue at + size, view[size:]
        }
        let word = s.to_lower()
        if position is (LineStart | Mnemonic) && rest is [':', ..] {
          sink.push(at, end, declaration)
          position = Mnemonic
          continue end, rest
        }
        match position {
          LineStart => {
            sink.push(at, end, declaration)
            position = Mnemonic
          }
          Defined => {
            sink.push(at, end, declaration)
            position = Operand(condition=false)
          }
          Mnemonic if is_directive(word) => {
            sink.push(at, end, meta)
            position = Operand(condition=false)
          }
          Mnemonic => {
            sink.push(at, end, keyword)
            // `jp.lil nz` takes a condition as `jp` does.
            let base = match word.find(".") {
              Some(i) => word[:i]
              None => word
            }
            position = Operand(condition=takes_condition(base))
          }
          Operand(condition~) => {
            let tag = if condition && is_condition(word) {
              keyword
            } else if is_register(word, ez80) {
              register
            } else {
              variable
            }
            sink.push(at, end, tag)
            position = Operand(condition=false)
          }
        }
        continue end, rest
      }
      (re"^:", after=rest) => {
        sink.push(at, at + 1, punctuation)
        if position is Operand(_) {
          // After `label:` comes the mnemonic.
          position = Mnemonic
        }
        continue at + 1, rest
      }
      (re"^[,()\[\]]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        position = Operand(condition=false)
        continue at + 1, rest
      }
      // `$` alone is the current address.
      (re"^\$", after=rest) => {
        sink.push(at, at + 1, register)
        position = Operand(condition=false)
        continue at + 1, rest
      }
      (re"^[+\-*/%&\|^~<>=!]+" as s, after=rest) => {
        sink.push(at, at + s.length(), operator)
        position = Operand(condition=false)
        continue at + s.length(), rest
      }
      (re"^." as c, after=rest) => continue at + c.utf16_len(), rest
    }
  }
}
