// JavaScript and TypeScript indentation as rules (`@syntax.IndentRules`).

///|
/// JavaScript's and TypeScript's indentation rules, close to VS Code's:
/// brackets, `case` labels one level inside their `switch`, a brace-less
/// `if (x)`, `else` or `=>` indenting the next line, and a statement left
/// unfinished by an operator, or carried on by a line starting with `.` or
/// an operator, one level in. Lines inside a block comment or a template
/// string are kept as they are.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    indent_after=is_case_label,
    indent_next~,
    continues=ends_with_operator,
    continued=starts_with_operator,
    inside=facts => if starts_with_label(facts) { Some(1) } else { None },
    // On Enter a line inside one takes the previous line's indentation.
    literal=state => {
      let template = state.stack is More(Template, ..)
      if state.comment != NoComment || state.string != 0 || template {
        Some(Pass)
      } else {
        None
      }
    },
    stars=state => state.comment != NoComment,
    // Upstream's `electricInput`, with the other closers, and the starts
    // of continued lines: `.`, a spread's `...` (which takes back the
    // indentation its first `.` added), `?` and `:`.
    electric=@syntax.Electric::new(
      words=["default:", "{", "}", "]", ")", ".", "...", "?", ":"],
      patterns=[(case_label_source, case_label)],
    ),
  )
}

///|
/// JSON's indentation rules: brackets only.
fn json_rules() -> @syntax.IndentRules[Bool] {
  @syntax.IndentRules::new()
}

///|
/// Upstream's `electricInput` `case` label, `/^\s*case .*?:$/`, as a
/// JavaScript regular expression source.
let case_label_source : String = "^\\s*case .*?:$"

///|
/// The portable test of `case_label_source`.
fn case_label(before : StringView) -> Bool {
  // JavaScript's `\s`: the text before the cursor may hold line breaks.
  let mut i = 0
  while i < before.length() &&
        (is_space(before[i]) || before[i] is ('\n' | '\r')) {
    i += 1
  }
  let rest = before[i:]
  let n = rest.length()
  guard n >= 6 && rest[:5] == "case " && rest[n - 1] == ':' else {
    return false
  }
  for k in 5..<(n - 1) {
    if rest[k] is ('\n' | '\r' | '\u{2028}' | '\u{2029}') {
      return false
    }
  }
  true
}

///|
/// Whether `piece` is the keyword `word`.
fn is_keyword(
  facts : @syntax.LineFacts,
  piece : @syntax.Piece,
  word : String,
) -> Bool {
  piece.kind is Some(Keyword) && facts.piece_text(piece) == word
}

///|
/// Whether the line starts with `case` or `default`.
fn starts_with_label(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [first, ..] =>
      is_keyword(facts, first, "case") || is_keyword(facts, first, "default")
    [] => false
  }
}

///|
/// Whether the line is a `case` or `default` label with nothing after its
/// colon: its body goes on the next lines.
fn is_case_label(facts : @syntax.LineFacts) -> Bool {
  guard starts_with_label(facts) else { return false }
  match facts.pieces() {
    [.., last] => facts.piece_text(last) == ":"
    [] => false
  }
}

///|
/// Whether the line is a header whose body is the next line alone: it ends
/// with `=>`, `else`, `do`, or the condition of `if`, `for`, `while` or
/// `with`.
fn indent_next(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces.last() is Some(last) else { return false }
  match facts.piece_text(last) {
    "=>" => true
    "else" | "do" => last.kind is Some(Keyword)
    ")" => {
      // The opening parenthesis, and the word before it.
      let mut depth = 0
      for k = pieces.length() - 1; k >= 0; k = k - 1 {
        match facts.piece_text(pieces[k]) {
          ")" => depth += 1
          "(" => {
            depth -= 1
            if depth == 0 {
              guard k > 0 else { return false }
              let mut word = pieces[k - 1]
              // `for await (`.
              if is_keyword(facts, word, "await") && k > 1 {
                word = pieces[k - 2]
              }
              return word.kind is Some(Keyword) &&
                facts.piece_text(word) is ("if" | "for" | "while" | "with")
            }
          }
          _ => ()
        }
      }
      false
    }
    _ => false
  }
}

///|
/// Whether the line ends with an operator that wants an operand on the
/// next line, as `x =`, `a &&` or a ternary's `b :` does. (`<`, `>`, `>>`
/// and `>>>` are left out: they end TypeScript's type arguments.)
fn ends_with_operator(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [.., last] =>
      facts.piece_text(last) == ":" ||
      (
        last.kind is Some(Operator) &&
        !(facts.piece_text(last)
        is ("++" | "--" | "=>" | "!" | "<" | ">" | ">>" | ">>>"))
      )
    [] => false
  }
}

///|
/// Whether the line carries on the statement above: it starts with `.`
/// (not a spread's `...`), `?`, `:` or a binary operator (`+`, `-` and `*`
/// only with a space after them, so that `-1` and a generator's `*gen()`
/// are not).
fn starts_with_operator(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [first, ..] =>
      match facts.piece_text(first) {
        "." => facts.text.get(first.start + 1) != Some('.')
        // `?` also starts `?.`, which is punctuation.
        ":" | "?" => true
        "!" | "~" | "++" | "--" | "..." => false
        // `-1` and `*gen()` are not continuations; `- b` and `+ tax` are.
        "+" | "-" | "*" =>
          first.kind is Some(Operator) &&
          facts.text.get(first.end) is (None | Some(' ' | '\t'))
        _ => first.kind is Some(Operator)
      }
    [] => false
  }
}
