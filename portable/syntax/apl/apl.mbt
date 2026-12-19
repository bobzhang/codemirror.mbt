///|
/// APL as a `Mode[Unit]`. Strings and comments end with their line, and
/// whether a glyph is applied monadically or dyadically does not change its
/// tag, so every line starts in plain code.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("apl", initial=(), tokenize_line~)
}

///|
/// The APL mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
let string : @syntax.Tag = @syntax.Tag::new(String)

///|
let number : @syntax.Tag = @syntax.Tag::new(Number)

///|
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let variable : @syntax.Tag = @syntax.Tag::new(Variable)

///|
let primitive : @syntax.Tag = @syntax.Tag::new(Function).add(Builtin)

///|
let system_name : @syntax.Tag = variable.add(Builtin)

///|
let constant : @syntax.Tag = variable.add(Readonly).add(Builtin)

///|
/// Primitive functions.
fn is_primitive(c : Char) -> Bool {
  c
  is ('+'
  | '-'
  | '−'
  | '×'
  | '÷'
  | '⌈'
  | '⌊'
  | '|'
  | '∣'
  | '⍳'
  | '⍸'
  | '?'
  | '*'
  | '⋆'
  | '⍟'
  | '○'
  | '!'
  | '⌹'
  | '<'
  | '≤'
  | '='
  | '>'
  | '≥'
  | '≠'
  | '≡'
  | '≢'
  | '∊'
  | '∈'
  | '⍷'
  | '∪'
  | '∩'
  | '~'
  | '∼'
  | '∨'
  | '∧'
  | '⍱'
  | '⍲'
  | '⍴'
  | ','
  | '⍪'
  | '⌽'
  | '⊖'
  | '⍉'
  | '↑'
  | '↓'
  | '⊂'
  | '⊃'
  | '⊆'
  | '⌷'
  | '⍋'
  | '⍒'
  | '⊤'
  | '⊥'
  | '⍕'
  | '⍎'
  | '⊣'
  | '⊢'
  | '⌸')
}

///|
/// Primitive operators, which take functions as operands.
fn is_operator(c : Char) -> Bool {
  c
  is ('/'
  | '⌿'
  | '\\'
  | '⍀'
  | '¨'
  | '⍣'
  | '.'
  | '∘'
  | '⍨'
  | '⍤'
  | '⍥'
  | '@'
  | '⌺'
  | '⌶'
  | '⍠'
  | '←'
  | '→')
}

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  for at = 0, view = line {
    lexmatch view with longest {
      re"^$" => break
      (re"^[ \t]+" as s, after=rest) => continue at + s.length(), rest
      (re"^[⍝#].*" as s, after=rest) => {
        sink.push(at, at + s.length(), comment)
        continue at + s.length(), rest
      }
      (re"^'(?:[^']|'')*'?" as s, after=rest) => {
        sink.push(at, at + s.length(), string)
        continue at + s.length(), rest
      }
      (re"^\"[^\"]*\"?" as s, after=rest) => {
        sink.push(at, at + s.length(), string)
        continue at + s.length(), rest
      }
      (
        re"^¯?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE]¯?[0-9]+)?(?:[jJ]¯?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE]¯?[0-9]+)?)?" as s,
        after=rest,
      ) => {
        sink.push(at, at + s.length(), number)
        continue at + s.length(), rest
      }
      // Dyalog control structures: `:If`, `:EndFor`.
      (re"^:[A-Za-z]+" as s, after=rest) => {
        sink.push(at, at + s.length(), keyword)
        continue at + s.length(), rest
      }
      (re"^[⎕⍞][A-Za-z_0-9]*" as s, after=rest) => {
        sink.push(at, at + s.length(), system_name)
        continue at + s.length(), rest
      }
      (re"^(?:⍺⍺|⍵⍵|[⍺⍵∇])" as s, after=rest) => {
        sink.push(at, at + s.length(), system_name)
        continue at + s.length(), rest
      }
      (re"^⍬", after=rest) => {
        sink.push(at, at + 1, constant)
        continue at + 1, rest
      }
      (re"^[A-Za-z_∆⍙][A-Za-z_0-9∆⍙¯]*" as s, after=rest) => {
        let end = at + s.length()
        // A name assigned to is being defined.
        let tag = if rest.trim_start(chars=" ") is ['←', ..] {
          variable.add(Declaration)
        } else {
          variable
        }
        sink.push(at, end, tag)
        continue end, rest
      }
      (re"^[()\[\]{};◇⋄]", after=rest) => {
        sink.push(at, at + 1, punctuation)
        continue at + 1, rest
      }
      (re"^." as c, after=rest) => {
        let end = at + c.utf16_len()
        if is_primitive(c) {
          sink.push(at, end, primitive)
        } else if is_operator(c) {
          sink.push(at, end, operator)
        }
        continue end, rest
      }
    }
  }
}
