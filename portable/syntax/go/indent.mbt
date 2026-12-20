///|
/// What a CodeMirror 5 Go context closes: the document's top level, a
/// bracket, or a block that has just seen `case` or `default`. `Hash`
/// keeps the indenter's contract and `Debug` serves the tests, so neither
/// is called outside them.
#warnings("-unused_value")
#derive(Eq, Hash, Debug)
priv enum Ctx {
  Top
  Paren
  Bracket
  Brace
  /// A context whose line had `case` or `default`. The next line that is
  /// read turns it back into a block (`Brace`), so only the line right
  /// after it sees it.
  Case
}

///|
/// CodeMirror 5's Go indentation. Its state is CodeMirror's context stack,
/// with the top level at the bottom: each context keeps the indentation of
/// the line that opened it (`base`), its opener's column, and whether code
/// followed the opener on its line (`aligned`).
///
/// Upstream's quirks are kept, since they decide its answers:
/// - a closer pops the innermost context only, and only when it is of the
///   closer's kind (`)` leaves `{` open, and the top level is never
///   popped);
/// - closing a context resets the line's indentation to that of the line
///   that opened it, so brackets opened later on the line indent from
///   there;
/// - `case` and `default` mark the innermost context, whatever it is, and
///   the next line read (a whitespace-only one included, but not an empty
///   one) turns the mark into a block if it is still innermost;
/// - a `case` or `default` right after a line that had one goes to the
///   switch's own indentation, while other lines in a switch body,
///   including the first `case`, go one unit past it.
///
/// One is not: upstream ignores a `}` that meets a context marked by
/// `case`, so the `}` after an empty `default:` stays at the case body's
/// indentation, and `{ default: }` on one line never closes. Here `}`
/// closes a marked context as it closes a block (the top level, as ever,
/// excepted).
fn indenter() -> @syntax.Indenter[State, @syntax.Frames[Ctx]] {
  @syntax.Indenter::new(
    initial=config => {
      @syntax.Frames::empty().push(
        @syntax.Frame::new(
          Top,
          base=config.base - config.unit,
          column=0,
          aligned=false,
        ),
      )
    },
    advance=(frames, _, facts, _, _) => advance(frames, facts),
    suggest=(frames, state, target, config) => {
      guard state is Code else { return Pass }
      guard frames.top() is Some(ctx) else { return Column(config.base) }
      let after = target.after
      if ctx.kind is Case &&
        (starts_word(after, "case") || starts_word(after, "default")) {
        return Column(ctx.base)
      }
      let closing = match (ctx.kind, after) {
        (Paren, [')', ..]) | (Bracket, [']', ..]) | (Brace, ['}', ..]) => true
        // Not upstream's: a marked block closes too, but not the top level.
        (Case, ['}', ..]) => frames.depth() > 1
        _ => false
      }
      Column(
        match (ctx.aligned, closing) {
          (true, true) => ctx.column
          (true, false) => ctx.column + 1
          (false, true) => ctx.base
          (false, false) => ctx.base + config.unit
        },
      )
    },
    electric=@syntax.Electric::new(chars="{}):"),
  )
}

///|
/// The contexts after a line, as upstream's `token` leaves them.
fn advance(
  frames : @syntax.Frames[Ctx],
  facts : @syntax.LineFacts,
) -> @syntax.Frames[Ctx] {
  // CodeMirror hands an empty line to `blankLine`, which Go lacks.
  if facts.text.length() == 0 {
    return frames
  }
  let mut frames = frames
  if frames.top() is Some(ctx) && ctx.kind is Case {
    frames = frames.pop().push(retype(ctx, Brace))
  }
  // The line's indentation, until a closer resets it.
  let mut indented = facts.indent
  let text = facts.text
  // Columns count on from the last opener, so the line is read once.
  let mut last = 0
  let mut column = 0
  for token in facts.tokens {
    match token.tag.token_type() {
      Punctuation =>
        for at in token.start..<token.end {
          let opened : Ctx? = match text[at] {
            '{' => Some(Brace)
            '[' => Some(Bracket)
            '(' => Some(Paren)
            _ => None
          }
          if opened is Some(kind) {
            for i in last..<at {
              column = if text[i] == '\t' {
                column + facts.tab_size - column % facts.tab_size
              } else {
                column + 1
              }
            }
            last = at
            frames = frames.push(
              @syntax.Frame::new(
                kind,
                base=indented,
                column~,
                aligned=facts.code_from(at + 1),
              ),
            )
            continue
          }
          let closed : Ctx? = match text[at] {
            '}' => Some(Brace)
            ']' => Some(Bracket)
            ')' => Some(Paren)
            _ => None
          }
          if closed is Some(kind) &&
            frames.top() is Some(ctx) &&
            (ctx.kind == kind || (ctx.kind is Case && kind is Brace)) &&
            frames.depth() > 1 {
            indented = ctx.base
            frames = frames.pop()
          }
        }
      Comment | String | Escape | Number => ()
      // Any word: upstream reads `.` as a number, so even `p.case` marks
      // a `case`.
      _ =>
        for at in token.start..<token.end {
          if starts_upstream_word(text, token.start, at) &&
            (marks_case(text[at:], "case") || marks_case(text[at:], "default")) &&
            frames.top() is Some(ctx) &&
            !(ctx.kind is Case) {
            frames = frames.pop().push(retype(ctx, Case))
          }
        }
    }
  }
  frames
}

///|
fn retype(frame : @syntax.Frame[Ctx], kind : Ctx) -> @syntax.Frame[Ctx] {
  @syntax.Frame::new(
    kind,
    base=frame.base,
    column=frame.column,
    aligned=frame.aligned,
  )
}

///|
/// Whether `text` starts with `word` followed by a word boundary, as
/// JavaScript's `\b` sees one.
fn starts_word(text : StringView, word : String) -> Bool {
  text.has_prefix(word) &&
  !(text.get(word.length()) is Some('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_'))
}

///|
/// Whether `text` starts with the whole word `word`, as upstream reads
/// words.
fn marks_case(text : StringView, word : String) -> Bool {
  text.has_prefix(word) &&
  !(text.get(word.length()) is Some(c) && upstream_word_part(c))
}

///|
/// Whether a word starts at `at` in a token starting at `start`, as
/// upstream splits words: the tokenizer splits them as upstream does,
/// except that upstream counts `$` as a word character.
fn starts_upstream_word(text : StringView, start : Int32, at : Int32) -> Bool {
  if at == 0 {
    true
  } else if at == start {
    text[at - 1] != '$'
  } else {
    !upstream_word_part(text[at - 1])
  }
}

///|
/// A character of an upstream word: `[\w$_\xa1-\uffff]`.
fn upstream_word_part(c : UInt16) -> Bool {
  is_word_part(c) || c == '$'
}
