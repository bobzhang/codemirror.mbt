///|
/// Unified and git diffs as a `Mode[Bool]`.
///
/// Inside a hunk, a line is inserted (`+`), deleted (`-`), context (a space)
/// or a `\ No newline` note. Outside hunks, `diff`, `---` and `+++` lines
/// are file headers. The state is whether the line being started is inside a
/// hunk: a `@@` line opens one and a line that cannot belong to it closes it,
/// so a deleted line that reads `-- x` is not taken for a `---` header.
pub fn mode() -> @syntax.Mode[Bool] {
  @syntax.Mode::new("diff", initial=false, tokenize_line~)
}

///|
/// The diff mode with its state erased.
pub let tokenizer : @syntax.Tokenizer = mode().tokenizer()

///|
let inserted : @syntax.Tag = @syntax.Tag::new(Inserted)

///|
let deleted : @syntax.Tag = @syntax.Tag::new(Deleted)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let comment : @syntax.Tag = @syntax.Tag::new(Comment)

///|
fn tokenize_line(
  line : StringView,
  in_hunk : Bool,
  sink : @syntax.TokenSink,
) -> Bool {
  let n = line.length()
  match line {
    ['@', '@', ..] => {
      sink.push(0, n, meta)
      true
    }
    ['+', ..] if in_hunk => {
      sink.push(0, n, inserted)
      true
    }
    ['-', ..] if in_hunk => {
      sink.push(0, n, deleted)
      true
    }
    [' ', ..] | [] if in_hunk => true
    ['\\', ..] if in_hunk => {
      sink.push(0, n, comment)
      true
    }
    ['+', '+', '+', ' ' | '\t', ..]
    | ['-', '-', '-', ' ' | '\t', ..]
    | ['+', '+', '+']
    | ['-', '-', '-']
    | ['d', 'i', 'f', 'f', ' ', ..] => {
      sink.push(0, n, meta)
      false
    }
    ['+', ..] => {
      sink.push(0, n, inserted)
      false
    }
    ['-', ..] => {
      sink.push(0, n, deleted)
      false
    }
    _ => false
  }
}
