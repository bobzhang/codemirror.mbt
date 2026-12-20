// The C-like family's indentation as rules (`@syntax.IndentRules`).

///|
/// A dialect's indentation rules, close to the common formatters'
/// (clang-format, Google Java style, dotnet, ktfmt, dart format,
/// scalafmt): brackets; `case` and `default` labels one level inside their
/// `switch`, and their bodies one more; a brace-less `if (…)`, `for (…)`,
/// `while (…)`, `else` or `do` indenting the next line; a statement left
/// unfinished by an operator, or carried on by a line starting with `.`,
/// `?`, `:` or a binary operator, one level in. Lines inside a block
/// comment or a string spanning lines are kept as they are. Preprocessor
/// directives and `goto` labels go to the top level's column, and the
/// lines below look past them.
///
/// A declaration's header continued on a line starting with `extends`,
/// `implements`, `throws`, `where` and the like, or a constructor's `:`,
/// goes one level in, and the block it opens belongs to the declaration.
///
/// Per dialect: C++'s access labels (`public:`) sit at their class's level,
/// and a `namespace`'s or `extern "C"`'s block is not indented;
/// Scala's `case` labels are its `match` cases, ending with `=>`; Kotlin and
/// Ceylon have no labels (Ceylon's `case` blocks line up with their
/// `switch`).
fn rules(dialect : Dialect) -> @syntax.IndentRules[State] {
  let directives = config(dialect).preprocessor
  let objc = dialect is (ObjectiveC | ObjectiveCpp)
  @syntax.IndentRules::new(
    indent_after=facts => is_label(facts, dialect),
    indent_next~,
    continues=facts => ends_with_operator(facts, dialect),
    continued=facts => {
      starts_with_operator(facts, objc~) ||
      (dialect is CSharp && continues_query(facts))
    },
    inside=facts => {
      if starts_label(facts, dialect) {
        Some(1)
      } else if access_label(facts, dialect) {
        Some(0)
      } else {
        None
      }
    },
    // On Enter a line inside one takes the previous line's indentation.
    literal=state => if state is Code { None } else { Some(Pass) },
    stars=state => state is Comment(_),
    header=continues_header,
    flat=facts => dialect is (Cpp | ObjectiveCpp) && opens_namespace(facts),
    aside?=if directives {
      Some(facts => is_directive(facts) || goto_label(facts))
    } else {
      None
    },
    electric=@syntax.Electric::new(
      words=[
        "default:", "default ->", "public:", "protected:", "private:", "{", "}",
        "]", ")", ".", "..", "...", "?", ":",
      ],
      patterns=[(case_label_source, case_label)],
    ),
  )
}

///|
/// A `case` label, typed whole, as a JavaScript regular expression source:
/// ending with `:`, or with Java's `->` or Scala's `=>`.
let case_label_source : String = "^\\s*case .*?(?::|->|=>)$"

///|
/// The portable test of `case_label_source`.
fn case_label(before : StringView) -> Bool {
  // JavaScript's `\s`: the text before the cursor may hold line breaks.
  let mut i = 0
  while i < before.length() && (is_space(before[i]) || is_line_break(before[i])) {
    i += 1
  }
  let rest = before[i:]
  let n = rest.length()
  guard n >= 6 && rest[:5] == "case " else { return false }
  for k in 5..<n {
    if is_line_break(rest[k]) {
      return false
    }
  }
  rest[n - 1] == ':' ||
  (n >= 7 && rest[n - 1] == '>' && rest[n - 2] is ('-' | '='))
}

///|
/// JavaScript's `\s`, less the line breaks.
fn is_space(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\u{0B}' | '\u{0C}' | '\u{A0}' | '\u{FEFF}' | '\u{1680}') ||
  (c >= '\u{2000}' && c <= '\u{200A}') ||
  c is ('\u{202F}' | '\u{205F}' | '\u{3000}')
}

///|
/// The line breaks JavaScript's `.` does not match.
fn is_line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | '\u{2028}' | '\u{2029}')
}

///|
fn text_of(facts : @syntax.LineFacts, piece : @syntax.Piece) -> StringView {
  facts.piece_text(piece)
}

///|
/// Whether `piece` is the keyword `word`.
fn is_keyword(
  facts : @syntax.LineFacts,
  piece : @syntax.Piece,
  word : String,
) -> Bool {
  piece.kind is Some(Keyword) && text_of(facts, piece) == word
}

///|
/// Whether the line starts with a `case` or `default` label: in Scala a
/// `match` case (not `case class` or `case object`), and Java's `default`
/// only before `:` or `->` (not an interface's default method). Kotlin and
/// Ceylon have none.
fn starts_label(facts : @syntax.LineFacts, dialect : Dialect) -> Bool {
  guard facts.pieces() is [first, .. rest] else { return false }
  match dialect {
    Kotlin | Ceylon => false
    Scala =>
      is_keyword(facts, first, "case") &&
      !(rest is [second, ..] && text_of(facts, second) is ("class" | "object"))
    _ =>
      is_keyword(facts, first, "case") ||
      (
        is_keyword(facts, first, "default") &&
        rest is [second, ..] &&
        text_of(facts, second) is (":" | "->")
      )
  }
}

///|
/// Whether the line is a label with nothing after it: its body goes on the
/// next lines. A `case` label ends with `:`, Java's `->` or Scala's `=>`.
fn is_label(facts : @syntax.LineFacts, dialect : Dialect) -> Bool {
  if access_label(facts, dialect) {
    return true
  }
  guard starts_label(facts, dialect) && facts.pieces() is [.., last] else {
    return false
  }
  text_of(facts, last) is (":" | "->" | "=>")
}

///|
/// Whether the line is a C++ access label alone: `public:`.
fn access_label(facts : @syntax.LineFacts, dialect : Dialect) -> Bool {
  guard dialect is (Cpp | ObjectiveCpp) else { return false }
  match facts.pieces() {
    [first, colon] =>
      first.kind is Some(Keyword) &&
      text_of(facts, first) is ("public" | "protected" | "private") &&
      text_of(facts, colon) == ":"
    _ => false
  }
}

///|
/// Whether the line is a preprocessor directive, other than C#'s
/// `#region` and `#endregion`, which go with the code.
fn is_directive(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [first, ..] &&
    first.kind is Some(Meta) &&
    text_of(facts, first) is ['#', .. name] else {
    return false
  }
  let mut i = 0
  while i < name.length() && name[i] is (' ' | '\t') {
    i += 1
  }
  !(name[i:] is ("region" | "endregion"))
}

///|
/// Whether the line carries on a declaration's header: it starts with
/// `extends`, `implements`, `throws`, `permits`, `where`, `with`,
/// `satisfies`, `of`, `requires`, or a constructor's initializers' `:`
/// (not `::`).
fn continues_header(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [first, ..] else { return false }
  match text_of(facts, first) {
    ":" => facts.text.get(first.end) != Some(':')
    "extends"
    | "implements"
    | "throws"
    | "permits"
    | "where"
    | "with"
    | "satisfies"
    | "of"
    | "requires" => first.kind is Some(Keyword)
    _ => false
  }
}

///|
/// Whether the line carries on a C# query: it starts with `select`,
/// `orderby`, `group`, `join`, `let` or `into` (`where` is a header).
fn continues_query(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [first, ..] && first.kind is Some(Keyword) else {
    return false
  }
  text_of(facts, first)
  is ("select" | "orderby" | "group" | "join" | "let" | "into")
}

///|
/// Whether the line opens a C++ `namespace` or `extern "C"` block, which
/// clang-format does not indent (not `extern "C" int f() {`).
fn opens_namespace(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces.last() is Some(last) && text_of(facts, last) == "{" else {
    return false
  }
  for i, piece in pieces {
    match text_of(facts, piece) {
      "namespace" => return piece.kind is Some(Keyword)
      "extern" =>
        return piece.kind is Some(Keyword) &&
          i + 3 == pieces.length() &&
          pieces[i + 1].kind is Some(String)
      "inline" | "export" => continue
      _ => return false
    }
  }
  false
}

///|
/// Whether the line is a `goto` label alone, `end:` (not a ternary's
/// `1 :`).
fn goto_label(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [name, colon] &&
    name.kind is (None | Some(Variable)) &&
    text_of(facts, colon) == ":" &&
    facts.text.get(colon.end) != Some(':') else {
    return false
  }
  let word = text_of(facts, name)
  for c in word {
    guard c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_') else {
      return false
    }
  }
  !(word is ['0'..<='9', ..])
}

///|
/// Whether the line is a header whose body is the next line alone: it ends
/// with `else`, `do`, or the condition of `if`, `for`, `foreach` or
/// `while` (not a `do` loop's `} while (…)`).
fn indent_next(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces.last() is Some(last) else { return false }
  match text_of(facts, last) {
    "else" | "do" => last.kind is Some(Keyword)
    ")" => {
      // The opening parenthesis, and the word before it.
      let mut depth = 0
      for k = pieces.length() - 1; k >= 0; k = k - 1 {
        match text_of(facts, pieces[k]) {
          ")" => depth += 1
          "(" => {
            depth -= 1
            if depth == 0 {
              guard k > 0 else { return false }
              let word = pieces[k - 1]
              guard word.kind is Some(Keyword) else { return false }
              return match text_of(facts, word) {
                "if" | "for" | "foreach" => true
                "while" => text_of(facts, pieces[0]) != "}"
                _ => false
              }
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
/// next line, as `x =`, `a &&`, a ternary's `a ?` and `b :` or Kotlin's
/// `1 ->` does. Left out: `<`, `>` and `>>`, which end type arguments; `*`
/// and `&` after a type, which end C's pointer and reference types;
/// Kotlin's `?`, which ends a nullable type; and postfix `++`, `--` and
/// `!!`.
fn ends_with_operator(facts : @syntax.LineFacts, dialect : Dialect) -> Bool {
  let pieces = facts.pieces()
  guard pieces.last() is Some(last) else { return false }
  let before = if pieces.length() > 1 {
    Some(pieces[pieces.length() - 2])
  } else {
    None
  }
  match text_of(facts, last) {
    // A ternary's `b :`, not `std::` (labels indent by `indent_after`, and
    // `goto` labels are set aside).
    ":" => facts.text.get(last.start - 1) != Some(':')
    _ if !(last.kind is Some(Operator)) => false
    "++" | "--" | "!" | "!!" | "<" | ">" | ">>" | ">>>" => false
    // Kotlin's `String?`.
    "?" => dialect != Kotlin
    // `char *`, `const T &`, `auto &&`; `import kotlin.math.*`.
    "*" | "&" | "**" | "&&" =>
      !(before is Some(piece) &&
      (
        piece.kind is Some(Type) ||
        text_of(facts, piece) is ("." | "const" | "volatile" | "auto")
      ))
    _ => true
  }
}

///|
/// Whether the line carries on the statement above: it starts with `.` or
/// Dart's `..` (not `...`), `?` (Kotlin's `?.` and `?:`), `:` (not `::`),
/// or a binary operator. `+`, `-`, `*`, `&` and `^` count only with a space
/// after them, so that `-1`, `*p`, `&x` and a block's `^(…)` do not, nor do
/// Objective-C's method lines, `- (void)run`.
fn starts_with_operator(facts : @syntax.LineFacts, objc~ : Bool) -> Bool {
  guard facts.pieces() is [first, ..] else { return false }
  let text = facts.text
  let after = text.get(first.end)
  let sign = text_of(facts, first)
  match sign {
    "." => !(after is Some('.') && text.get(first.end + 1) is Some('.'))
    ":" => after != Some(':')
    "!" | "~" | "++" | "--" | "!!" => false
    "+" | "-" | "*" | "&" | "^" => {
      guard first.kind is Some(Operator) && after is (None | Some(' ' | '\t')) else {
        return false
      }
      if objc && sign is ("+" | "-") {
        // `- (void)run`: a method.
        let mut i = first.end
        while text.get(i) is Some(' ' | '\t') {
          i += 1
        }
        return text.get(i) != Some('(')
      }
      true
    }
    _ => first.kind is Some(Operator)
  }
}
