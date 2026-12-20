// MoonBit's outline folds, as openseek's editor finds them
// (`moonbit_outline_folding.mbt`): the bodies of top-level declarations,
// which fold from their opening brace and keep the whole header visible, and
// runs of plain `//` comments at the top level. MoonBit has no block
// comments, so the scan has none. Multi-line `#|` and `$|` strings fold too,
// anywhere, keeping the line before them visible.

///|
/// MoonBit's outline pass (`@syntax.FoldRule::Outline`).
let outline : @syntax.Outline = @syntax.Outline::new(
  "moonbit", moonbit_source_folds,
)

///|
/// Horizontal trivia accepted by the MoonBit lexer, including BOM.
fn is_moonbit_outline_space(code : Int32) -> Bool {
  code
  is (' '
  | '\t'
  | '\u000B'
  | '\u000C'
  | '\r'
  | '\u00A0'
  | '\u1680'
  | '\u2000'..<='\u200A'
  | '\u202F'
  | '\u205F'
  | '\u3000'
  | '\uFEFF')
}

///|
fn moonbit_outline_trim_start(text : StringView) -> StringView {
  for i, c in text {
    if !is_moonbit_outline_space(c.to_int()) {
      return text[i:]
    }
  }
  text[text.length():]
}

///|
fn is_moonbit_outline_identifier_start(code : Int32) -> Bool {
  (code >= 'a' && code <= 'z') ||
  (code >= 'A' && code <= 'Z') ||
  code == '_' ||
  (code >= 0x80 && !is_moonbit_outline_space(code))
}

///|
fn is_moonbit_outline_identifier_continue(code : Int32) -> Bool {
  is_moonbit_outline_identifier_start(code) || (code >= '0' && code <= '9')
}

///|
/// Whether a top-level line ending in `code` leaves a binding lexically
/// unfinished — `let header =` or a trailing binary operator — so following
/// lines continue the same construct. Postfix markers (`?` in `-> Item?`,
/// `~` labels) end a construct and are not continuations. A continuation
/// line that instead begins with its operator (a leading-dot method chain,
/// a split `-> Int` return clause) is invisible to this tail check;
/// `is_moonbit_leading_continuation_line` catches those when a run is
/// flushed.
fn is_moonbit_expression_continuation_code(code : Int32) -> Bool {
  match code {
    '='
    | '+'
    | '-'
    | '*'
    | '/'
    | '%'
    | '<'
    | '>'
    | '&'
    | '|'
    | '^'
    | ':'
    | ','
    | '.'
    | '!' => true
    _ => false
  }
}

///|
/// Whether a line's first token continues the construct above it — a
/// leading binary operator, `->` return clause, `.` method chain, a
/// deferred initializer `=`, an opening delimiter (`(`, `[`, `{` never
/// start a top-level construct), or a continuation keyword (`else`, `catch`,
/// `noraise`, `raise`, `is`, `as`, `derive` — none of which can start a
/// top-level construct). A comment run terminated by such a line sits inside
/// that construct rather than at the top level. A leading `//` is a comment
/// and continues nothing.
fn is_moonbit_leading_continuation_line(line : StringView) -> Bool {
  let mut index = 0
  while index < line.length() {
    let code = line[index].to_int()
    if is_moonbit_outline_space(code) {
      index += 1
      continue
    }
    let next = if index + 1 < line.length() {
      line[index + 1].to_int()
    } else {
      0
    }
    if is_moonbit_outline_identifier_start(code) {
      let mut end = index + 1
      while end < line.length() &&
            is_moonbit_outline_identifier_continue(line[end].to_int()) {
        end += 1
      }
      let word = line[index:end]
      return word == "else" ||
        word == "catch" ||
        word == "noraise" ||
        word == "raise" ||
        word == "is" ||
        word == "as" ||
        word == "with" ||
        word == "derive"
    }
    return match code {
      '/' => next != '/'
      '*' => true
      '(' | '[' | '{' => true
      '=' | '+' | '-' | '%' | '<' | '>' | '&' | '|' | '^' | ':' | ',' | '.' =>
        true
      _ => false
    }
  }
  false
}

///|
/// Whether the line's last meaningful token is a keyword operator that must
/// be followed by an operand, leaving the construct unfinished. `raise` and
/// `noraise` are excluded: they can validly end a bodyless signature
/// (`declare fn f() -> Int raise`). The scan records the first character of
/// the last token, so the word is read forward from `last_code_index`.
fn moonbit_line_ends_with_continuation_word(
  line : StringView,
  last_code : Int32,
  last_code_index : Int32,
) -> Bool {
  if !is_moonbit_outline_identifier_start(last_code) {
    return false
  }
  let mut end = last_code_index + 1
  while end < line.length() &&
        is_moonbit_outline_identifier_continue(line[end].to_int()) {
    end += 1
  }
  let word = line[last_code_index:end]
  word == "is" ||
  word == "as" ||
  word == "with" ||
  word == "else" ||
  word == "try" ||
  word == "match" ||
  word == "if" ||
  word == "in" ||
  word == "catch"
}

///|
/// Whether a line's first token is a plain `//` line comment. Doc comments
/// (`///`, including the `///|` block delimiter) document the adjacent
/// declaration and never join a comment run. A byte-order mark — present on
/// a BOM-prefixed file's first line — is ignorable like whitespace.
fn is_moonbit_plain_comment_line(line : StringView) -> Bool {
  let text = moonbit_outline_trim_start(line)
  text.has_prefix("//") && !text.has_prefix("///")
}

///|
/// Type headers can continue with a leading operator or delimiter even
/// when the previous line ends in a name. Ignore blank and comment lines
/// between the two parts of the declaration.
fn next_line_continues_type_header(
  lines : ArrayView[StringView],
  line_number : Int32,
) -> Bool {
  for n in (line_number + 1)..<=lines.length() {
    match moonbit_outline_trim_start(lines[n - 1]) {
      [] | ['/', '/', ..] => continue
      ['{' | ':' | '+' | '.' | '[' | '(', ..] => return true
      _ => return false
    }
  }
  false
}

///|
/// Finds brace-bodied top-level MoonBit functions and top-level plain-comment
/// runs without treating braces in comments, strings, interpolations, or raw
/// lines as source delimiters. Brace-bodied `struct`, `enum`, `extenum`, `trait`, and
/// `suberror` declarations fold the same way. A leading `#derive(...)`
/// stays above the fold. The function scan is intentionally
/// declaration-specific: `declare` and `=`-backed functions have no MoonBit
/// body, while qualified methods and formatted `impl ... with fn ...`
/// declarations are included. Comment runs require the line-start lexical
/// state to be top level, so lines inside block comments, brace/paren/bracket
/// constructs, or unfinished binding continuations never join a run, and a
/// run flushed by a leading-operator line is discarded as part of that
/// construct. One accepted boundary: a declaration keyword split from its
/// whole body by comments (`typealias` / comments / `Int as Id`) has no
/// lexical terminator to track, so those comments still fold.
fn moonbit_source_folds(
  lines : ArrayView[StringView],
) -> Array[@syntax.OutlineFold] {
  let folds : Array[@syntax.OutlineFold] = []
  let comment_runs : Array[(Int32, Int32)] = []
  let mut comment_run_start_line = 0
  let deferred_comment_runs : Array[(Int32, Int32)] = []
  let mut brace_depth = 0
  let mut function_keyword_line = 0
  let mut function_keyword_bracket_depth = 0
  // Set by the keyword that starts each function or type declaration.
  let mut declaration_is_type = false
  let mut pending_function_prefix_line = 0
  let mut pending_function_prefix_paren_depth = 0
  let mut pending_impl_start_line = 0
  let mut pending_impl_saw_with = false
  let mut pending_bodyless_declaration = false
  let mut pending_bodyless_saw_fn = false
  let mut pending_binding_declaration = false
  let mut pending_extern_declaration = false
  let mut declaration_start_line = 0
  let mut body_start_line = 0
  let mut body_start_ch = 0
  let mut paren_depth = 0
  let mut bracket_depth = 0
  let mut expression_nesting_depth = 0
  let mut pending_expression_continuation = false
  // Each line's last meaningful character, for the string folds.
  let last_codes : Array[Int32] = []
  for line_number in 1..<=lines.length() {
    let line = lines[line_number - 1]
    // Comment lines inside an in-progress declaration (between a formatted
    // signature's lines, or between `pub`/`impl` prefixes and their `fn`),
    // inside an unclosed paren/bracket continuation (a multi-line array or
    // argument list), or after a line that leaves a binding unfinished
    // (`let header =`, a trailing `+`) stay with their construct: folding
    // them would nest a comment run inside another fold's span and break
    // the disjoint document-order invariant of the host-fold list.
    let joins_comment_run = brace_depth == 0 &&
      expression_nesting_depth == 0 &&
      !pending_expression_continuation &&
      declaration_start_line == 0 &&
      function_keyword_line == 0 &&
      pending_function_prefix_line == 0 &&
      pending_impl_start_line == 0 &&
      !pending_bodyless_declaration &&
      !pending_binding_declaration &&
      !pending_extern_declaration &&
      is_moonbit_plain_comment_line(line)
    let mut index = 0
    let mut quote = 0
    let mut escaped = false
    let mut interpolation_depth = 0
    let interpolation_resume_depths : Array[Int32] = []
    let mut line_saw_equals = false
    let mut line_last_code = 0
    let mut line_last_code_index = -1
    while index < line.length() {
      let code = line[index].to_int()
      if quote == 0 && is_moonbit_outline_space(code) {
        index += 1
        continue
      }
      let next = if index + 1 < line.length() {
        line[index + 1].to_int()
      } else {
        0
      }
      // The line's last meaningful character, ignoring whitespace, trailing
      // `//` comments, and raw-line markers, feeds the binding-continuation
      // heuristic below.
      if !(quote == 0 && code == '/' && next == '/') &&
        !(quote == 0 && (code == '#' || code == '$') && next == '|') {
        line_last_code = code
        line_last_code_index = index
      }
      if quote != 0 {
        if escaped {
          escaped = false
        } else if quote == '"' && code == '\\' && next == '{' {
          interpolation_depth += 1
          interpolation_resume_depths.push(interpolation_depth)
          quote = 0
          index += 2
        } else if code == '\\' {
          escaped = true
        } else if code == quote {
          quote = 0
        }
        if !(quote == 0 &&
          interpolation_depth > 0 &&
          code == '\\' &&
          next == '{') {
          index += 1
        }
      } else if interpolation_depth > 0 {
        if code == '/' && next == '/' {
          break
        } else if code == '"' || code == '\'' {
          quote = code
          escaped = false
          index += 1
        } else if code == '{' {
          interpolation_depth += 1
          index += 1
        } else if code == '}' {
          if interpolation_resume_depths is [.., resume_depth] &&
            resume_depth == interpolation_depth {
            interpolation_resume_depths.pop() |> ignore
            interpolation_depth -= 1
            quote = '"'
          } else {
            interpolation_depth -= 1
          }
          index += 1
        } else {
          index += 1
        }
      } else if code == '/' && next == '/' {
        break
      } else if code == '#' && is_moonbit_outline_identifier_start(next) {
        // The attribute name and its payload form one token through end of line.
        break
      } else if (code == '#' || code == '$') && next == '|' {
        function_keyword_line = 0
        pending_function_prefix_line = 0
        pending_function_prefix_paren_depth = 0
        pending_impl_start_line = 0
        pending_impl_saw_with = false
        // A raw `#|`/`$|` line can validly end its multi-line literal, so it
        // completes any unfinished top-level binding.
        if brace_depth == 0 && expression_nesting_depth == 0 {
          pending_expression_continuation = false
        }
        break
      } else if code == '"' || code == '\'' {
        function_keyword_line = 0
        pending_function_prefix_line = 0
        pending_function_prefix_paren_depth = 0
        pending_impl_start_line = 0
        pending_impl_saw_with = false
        quote = code
        escaped = false
        index += 1
      } else if is_moonbit_outline_identifier_start(code) {
        let start = index
        index += 1
        while index < line.length() &&
              is_moonbit_outline_identifier_continue(line[index].to_int()) {
          index += 1
        }
        let word = line[start:index]
        if brace_depth == 0 && declaration_start_line == 0 {
          if word == "extern" {
            // An `extern "abi"` prefix may be split from its `fn`; the
            // state survives the quoted ABI and the next word releases it.
            pending_extern_declaration = true
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
          } else if word == "declare" {
            pending_bodyless_declaration = true
            pending_bodyless_saw_fn = false
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
            pending_impl_start_line = 0
            pending_impl_saw_with = false
          } else if pending_bodyless_declaration &&
            !pending_bodyless_saw_fn &&
            word == "fn" {
            // Keep the bodyless state through `fn` so comments split from
            // the declared name stay inside the declaration; the word after
            // `fn` — the name — releases it below. Words inside a generic
            // parameter list (`fn[T]`) are skipped, so the release happens
            // at the declared name itself.
            pending_bodyless_saw_fn = true
          } else if pending_bodyless_declaration &&
            !pending_bodyless_saw_fn &&
            (
              word == "pub" ||
              word == "priv" ||
              word == "all" ||
              word == "open" ||
              word == "async"
            ) {
            ()
          } else if pending_bodyless_declaration &&
            expression_nesting_depth == 0 {
            pending_bodyless_declaration = false
            pending_bodyless_saw_fn = false
          } else if pending_bodyless_declaration {
            ()
          } else if function_keyword_line > 0 &&
            function_keyword_bracket_depth == 0 {
            declaration_start_line = function_keyword_line
            function_keyword_line = 0
            paren_depth = 0
            bracket_depth = 0
          } else if word == "pub" || word == "priv" || word == "async" {
            if pending_function_prefix_line == 0 {
              pending_function_prefix_line = line_number
            }
          } else if pending_function_prefix_line > 0 &&
            pending_function_prefix_paren_depth > 0 &&
            (word == "all" || word == "open") {
            ()
          } else if word == "impl" {
            pending_impl_start_line = if pending_function_prefix_line > 0 {
              pending_function_prefix_line
            } else {
              line_number
            }
            pending_impl_saw_with = false
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
          } else if pending_impl_start_line > 0 && word == "with" {
            pending_impl_saw_with = true
          } else if pending_impl_start_line > 0 &&
            pending_impl_saw_with &&
            word == "async" {
            ()
          } else if pending_impl_start_line > 0 && word == "fn" {
            function_keyword_line = if pending_impl_saw_with {
              pending_impl_start_line
            } else {
              line_number
            }
            function_keyword_bracket_depth = 0
            declaration_is_type = false
            pending_impl_start_line = 0
            pending_impl_saw_with = false
          } else if !line_saw_equals &&
            word
            is ("fn" | "struct" | "enum" | "extenum" | "trait" | "suberror") {
            function_keyword_line = if pending_function_prefix_line > 0 {
              pending_function_prefix_line
            } else {
              line_number
            }
            function_keyword_bracket_depth = 0
            declaration_is_type = word != "fn"
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
          } else if word == "let" || word == "const" {
            // These declarations always take an initializer, so they stay
            // pending — keeping split forms like `let x` + later `= 1` out
            // of comment runs — until their `=` is reached. Bare-completable
            // forms (`type X`, `typealias Int as Id`, tuple structs) are
            // excluded: with no `=` or `{` to release them the state would
            // never clear.
            pending_binding_declaration = true
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
          } else {
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
          }
        }
        if word != "extern" {
          pending_extern_declaration = false
        }
      } else {
        if code == ';' && brace_depth == 0 && expression_nesting_depth == 0 {
          // The next token starts a new top-level declaration on this line.
          declaration_start_line = 0
          line_saw_equals = false
          pending_binding_declaration = false
          pending_bodyless_declaration = false
          pending_bodyless_saw_fn = false
          pending_extern_declaration = false
        }
        if function_keyword_line > 0 {
          match code {
            '[' => function_keyword_bracket_depth += 1
            ']' if function_keyword_bracket_depth > 0 =>
              function_keyword_bracket_depth -= 1
            // `fn @pkg.T::f` and `fn &Trait::f` (a trait object's method).
            '@' | '&' if function_keyword_bracket_depth == 0 => ()
            _ if function_keyword_bracket_depth == 0 => {
              function_keyword_line = 0
              function_keyword_bracket_depth = 0
            }
            _ => ()
          }
        }
        if pending_function_prefix_line > 0 && function_keyword_line == 0 {
          match code {
            '(' => pending_function_prefix_paren_depth += 1
            ')' if pending_function_prefix_paren_depth > 0 =>
              pending_function_prefix_paren_depth -= 1
            _ => {
              pending_function_prefix_line = 0
              pending_function_prefix_paren_depth = 0
            }
          }
        }
        if pending_impl_start_line > 0 && function_keyword_line == 0 {
          match code {
            '=' | ';' | '{' => {
              pending_impl_start_line = 0
              pending_impl_saw_with = false
            }
            _ => ()
          }
        }
        if declaration_start_line > 0 && body_start_line == 0 {
          match code {
            '(' => paren_depth += 1
            ')' => if paren_depth > 0 { paren_depth -= 1 }
            '[' => bracket_depth += 1
            ']' => if bracket_depth > 0 { bracket_depth -= 1 }
            // An extenum extension uses `+=` to introduce its body.
            '=' if !declaration_is_type &&
              paren_depth == 0 &&
              bracket_depth == 0 => {
              declaration_start_line = 0
              pending_function_prefix_line = 0
              pending_function_prefix_paren_depth = 0
              pending_impl_start_line = 0
              pending_impl_saw_with = false
              line_saw_equals = true
            }
            _ => ()
          }
        } else if code == '=' && brace_depth == 0 {
          line_saw_equals = true
          pending_binding_declaration = false
        }
        // Unlike `paren_depth`/`bracket_depth`, which only track an
        // in-progress function signature, this counts every lexical
        // paren/bracket so comment-run detection can see multi-line
        // continuations of non-function declarations.
        match code {
          '(' | '[' => expression_nesting_depth += 1
          ')' | ']' =>
            if expression_nesting_depth > 0 {
              expression_nesting_depth -= 1
            }
          _ => ()
        }
        if code == '{' {
          if brace_depth == 0 &&
            declaration_start_line > 0 &&
            body_start_line == 0 &&
            paren_depth == 0 &&
            bracket_depth == 0 {
            body_start_line = line_number
            body_start_ch = index
          }
          if brace_depth == 0 && declaration_start_line == 0 {
            pending_bodyless_declaration = false
            pending_bodyless_saw_fn = false
            pending_binding_declaration = false
            pending_extern_declaration = false
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
            pending_impl_start_line = 0
            pending_impl_saw_with = false
          }
          brace_depth += 1
        } else if code == '}' && brace_depth > 0 {
          brace_depth -= 1
          if brace_depth == 0 && body_start_line > 0 {
            // A whole-line fold would hide the next declaration in `}; let …`.
            let shares_closing_line = moonbit_outline_trim_start(
                line[index + 1:],
              )
              is [';', .. rest] &&
              !(moonbit_outline_trim_start(rest) is ([] | ['/', '/', ..]))
            // Lines and columns from 0: from after the brace, to the
            // closing brace, or, when the closing line goes on with the next
            // declaration, to the end of the line before it.
            let to = if shares_closing_line && line_number > body_start_line {
              (line_number - 2, lines[line_number - 2].length())
            } else {
              (line_number - 1, index)
            }
            folds.push(
              Body(
                header=declaration_start_line - 1,
                from=(body_start_line - 1, body_start_ch + 1),
                to~,
              ),
            )
            function_keyword_line = 0
            function_keyword_bracket_depth = 0
            pending_function_prefix_line = 0
            pending_function_prefix_paren_depth = 0
            pending_impl_start_line = 0
            pending_impl_saw_with = false
            declaration_start_line = 0
            body_start_line = 0
            paren_depth = 0
            bracket_depth = 0
          }
        }
        index += 1
      }
    }
    // Supertrait lists, qualified names and extenum extension headers can
    // continue across lines. Release completed bodyless types such as
    // `struct P(Int)` so they cannot claim a later declaration's body.
    if declaration_is_type &&
      declaration_start_line > 0 &&
      body_start_line == 0 &&
      paren_depth == 0 &&
      bracket_depth == 0 &&
      !(line_last_code is (0 | ':' | '+' | '.' | '=')) &&
      !next_line_continues_type_header(lines, line_number) {
      declaration_start_line = 0
    }
    last_codes.push(line_last_code)
    if joins_comment_run {
      if comment_run_start_line == 0 {
        comment_run_start_line = line_number
      }
    } else if line_last_code == 0 {
      // A trivia line — blank or doc-comment-only —
      // ends the run but defers the accept/discard decision until the next
      // meaningful line: every queued run before a continuation line (an
      // `else` arm after a commented gap) belongs to that construct.
      if comment_run_start_line > 0 && line_number - 1 > comment_run_start_line {
        deferred_comment_runs.push((comment_run_start_line, line_number - 1))
      }
      comment_run_start_line = 0
    } else {
      // A run terminated by a leading-operator line (`-> Int`, `.chain()`,
      // `= 1`) sits inside that continued construct and is discarded, along
      // with every run queued across the trivia gap above it — the previous
      // line's tail cannot reveal this kind of split.
      let continues_construct = is_moonbit_leading_continuation_line(line)
      if !continues_construct {
        for deferred_run in deferred_comment_runs {
          comment_runs.push(deferred_run)
        }
      }
      deferred_comment_runs.clear()
      if comment_run_start_line > 0 &&
        line_number - 1 > comment_run_start_line &&
        !continues_construct {
        comment_runs.push((comment_run_start_line, line_number - 1))
      }
      comment_run_start_line = 0
    }
    // Only a line that ends at the top level updates the continuation
    // state; lines ending inside braces or brackets leave it untouched, and
    // blank or comment-only lines carry it forward.
    if line_last_code != 0 && brace_depth == 0 && expression_nesting_depth == 0 {
      pending_expression_continuation = is_moonbit_expression_continuation_code(
          line_last_code,
        ) ||
        moonbit_line_ends_with_continuation_word(
          line, line_last_code, line_last_code_index,
        )
    }
  }
  for deferred_run in deferred_comment_runs {
    comment_runs.push(deferred_run)
  }
  if comment_run_start_line > 0 && lines.length() > comment_run_start_line {
    comment_runs.push((comment_run_start_line, lines.length()))
  }
  for run in comment_runs {
    folds.push(Comments(first=run.0 - 1, last=run.1 - 1))
  }
  moonbit_string_folds(lines, last_codes, folds)
  folds
}

///|
/// Whether a line is part of a multi-line string: its first token is `#|`
/// or `$|`. No other MoonBit token spans lines, so such a line is never
/// inside a comment or another string.
fn is_moonbit_string_line(line : StringView) -> Bool {
  moonbit_outline_trim_start(line) is ['#' | '$', '|', ..]
}

///|
/// The multi-line strings, anywhere in the file: each run of consecutive
/// `#|`/`$|` lines folds after the line that leads into it through its last
/// line. That line, which stays visible, is the line before the run when it
/// ends ready for an operand (`let x =`, `content=(`, `let x = #|…`, a
/// trailing `+`) or is a lone comment (`// language = javascript`).
/// Otherwise (no line before the run, a blank line, the end of a comment
/// run, whose fold would hide it, or a finished line such as `}`) the run
/// keeps its own first line visible, and a one-line run folds nothing.
/// `last_codes` holds each line's last meaningful character, 0 for none.
fn moonbit_string_folds(
  lines : ArrayView[StringView],
  last_codes : Array[Int32],
  folds : Array[@syntax.OutlineFold],
) -> Unit {
  let leads_in = (n : Int32) => {
    if n < 0 {
      return false
    }
    let line = lines[n]
    if is_moonbit_plain_comment_line(line) {
      return !(n > 0 && is_moonbit_plain_comment_line(lines[n - 1]))
    }
    let code = last_codes[n]
    code is ('(' | '[' | '{') || is_moonbit_expression_continuation_code(code)
  }
  let mut n = 0
  while n < lines.length() {
    guard is_moonbit_string_line(lines[n]) else {
      n += 1
      continue
    }
    let start = n
    while n < lines.length() && is_moonbit_string_line(lines[n]) {
      n += 1
    }
    let first = if leads_in(start - 1) { start - 1 } else { start }
    if n - 1 > first {
      folds.push(Strings(first~, last=n - 1))
    }
  }
}
