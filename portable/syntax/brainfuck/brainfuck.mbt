///|
/// Brainfuck as a `Mode[Unit]`. The eight commands are the whole language
/// and every other character is a comment, so nothing carries over a line
/// end.
pub fn mode() -> @syntax.Mode[Unit] {
  @syntax.Mode::new("brainfuck", initial=(), tokenize_line~)
}

///|
/// The Brainfuck mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
/// `+` and `-` change the current cell.
let operator : @syntax.Tag = @syntax.Tag::new(Operator)

///|
/// `<` and `>` move the pointer.
let keyword : @syntax.Tag = @syntax.Tag::new(Keyword)

///|
/// `.` and `,` write and read a byte.
let io : @syntax.Tag = @syntax.Tag::new(Function).add(Builtin)

///|
/// `[` and `]` delimit a loop.
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
fn tokenize_line(
  line : StringView,
  _state : Unit,
  sink : @syntax.TokenSink,
) -> Unit {
  for i in 0..<line.length() {
    let tag = match line[i] {
      ' ' | '\t' => continue
      '+' | '-' => operator
      '<' | '>' => keyword
      '.' | ',' => io
      '[' | ']' => punctuation
      _ => comment
    }
    sink.push(i, i + 1, tag)
  }
}
