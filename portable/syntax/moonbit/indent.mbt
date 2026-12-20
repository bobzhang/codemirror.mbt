///|
/// Where the next line goes, as of the end of a line.
#warnings("-unused_value")
#derive(Eq, Hash, Debug)
priv struct Layout {
  /// For each open bracket, latest first, the indentation of the line it
  /// belongs to: its closer goes there, and the lines inside one unit
  /// further.
  frames : @list.List[Int32]
  /// How many brackets are open.
  depth : Int32
  /// When the last code so far is a trailing `=` or `=>`, the column the
  /// next line continues at, one unit past that line; otherwise -1.
  continued : Int32
  /// While an expression spans lines, as a condition does after a
  /// trailing `&&`, the indentation of the line it started on; otherwise
  /// -1. It lasts past each line that ends with a binary operator, or with
  /// brackets open that it opened.
  statement : Int32
  /// How many brackets were open where the `statement` started.
  inside : Int32
  /// How far past the `statement` line's indentation its later lines go:
  /// one unit when it starts a construct of its own, with a keyword such
  /// as `if` or an assignment, the condition's column after `while`, and
  /// none for a bare expression.
  hang : Int32
  /// When the line before is a `#|` or `$|` string line, the column the
  /// next such line lines up at; otherwise -1.
  block : Int32
}

///|
let start : Layout = {
  frames: @list.List([]),
  depth: 0,
  continued: -1,
  statement: -1,
  inside: 0,
  hang: 0,
  block: -1,
}

///|
/// MoonBit's indentation. Like this project's CodeMirror 5-style MoonBit
/// mode, it keeps a stack of brackets:
///
/// - every `(`, `[` or `{` outside strings and comments pushes, and every
///   `)`, `]` or `}` pops, whatever bracket opened it;
/// - a line goes one unit past the line of the latest open bracket;
/// - a line that starts with closers (touching, as in `})`) goes to the
///   line of the outermost of them.
///
/// It adds what that mode lacks, as `moon fmt` lays code out:
///
/// - after a line that ends with `=` or `=>` (or `+=` and the like), the
///   next line goes one unit past it: a `let x =` value or a `match`
///   arm's body on its own line;
/// - after a line that ends with a binary operator such as `&&` or `+`,
///   the expression goes on one unit past its first line when that line
///   starts a construct (`if`, `let`, `return`, an assignment), under it
///   when it is a bare expression, and after `while`, lined up with the
///   condition;
/// - a `{` that ends a condition spanning lines (`if a &&` then `b {`)
///   belongs to the condition's first line, so its body and its `}` sit
///   by the `if`;
/// - a `#|` or `$|` line right after another lines up with it, so a
///   multiline string moves as a whole and the text after its markers is
///   never touched. After a string that starts after code (`let s = #|a`),
///   the next line goes one unit past that line. An empty line after such
///   a string lines up the same way, since Enter there most often
///   continues the block.
fn indenter() -> @syntax.Indenter[State, Layout] {
  @syntax.Indenter::new(
    initial=_ => start,
    advance=(layout, _, facts, _, config) => advance(layout, facts, config),
    suggest=(layout, _, target, config) => suggest(layout, target, config),
    electric=@syntax.Electric::new(words=["}", "]", ")"]),
  )
}

///|
/// Whether `text` at `at` starts a `#|` or `$|` string line.
fn raw_marker(text : StringView, at : Int32) -> Bool {
  at + 1 < text.length() && text[at] is ('#' | '$') && text[at + 1] == '|'
}

///|
/// The keywords that start a construct whose expression, when it spans
/// lines, goes on one unit in.
let constructs : @syntax.WordSet = @syntax.WordSet::new([
  "if", "else", "while", "for", "guard", "let", "const", "return", "raise", "match",
  "try", "loop", "defer",
])

///|
/// What a trailing operator means for the next line.
priv enum Trailing {
  /// `=`, `=>` or a compound assignment such as `+=`: a value on its own
  /// line follows.
  Assignment
  /// A binary operator: the expression goes on.
  Binary
  /// Anything else, such as a postfix `?` or `!`.
  Other
}

///|
fn trailing(op : StringView) -> Trailing {
  match op {
    "="
    | "=>"
    | "+="
    | "-="
    | "*="
    | "/="
    | "%="
    | "&="
    | "|="
    | "^="
    | "<<="
    | ">>=" => Assignment
    [.., '?' | '!' | '~'] => Other
    _ => Binary
  }
}

///|
fn advance(
  layout : Layout,
  facts : @syntax.LineFacts,
  config : @syntax.IndentConfig,
) -> Layout {
  if facts.blank {
    // A blank line ends a `#|` block, but not an expression.
    return if layout.block < 0 { layout } else { { ..layout, block: -1, } }
  }
  let text = facts.text
  let mut frames = layout.frames
  let mut depth = layout.depth
  // Open strings and `\{ ... }` interpolations, innermost last: bit `i` of
  // `strings` says whether context `i + 1` is a string. Only code outside
  // all of them counts. Touching tokens of one tag arrive as one, so each
  // is read code unit by code unit.
  let mut level = 0
  let mut strings = 0UL
  let mut code = false
  // How the line's code ends.
  let mut last : Trailing = Other
  let mut brace = false
  // How far the line's later lines would hang, should it end with a
  // binary operator.
  let mut hang = 0
  let mut seen = 0
  let mut leads_while = false
  // Where a `#|` or `$|` string starts, which runs to the end of the line.
  let mut raw = -1
  for token in facts.tokens {
    let kind = token.tag.token_type()
    if kind == Comment {
      continue
    }
    code = true
    last = if kind == Operator && level == 0 {
      trailing(text[token.start:token.end])
    } else {
      Other
    }
    seen += 1
    let word = text[token.start:token.end]
    if hang == 0 &&
      level == 0 &&
      (last is Assignment || (kind == Keyword && constructs.contains(word))) {
      hang = config.unit
    }
    // `moon fmt` lines a `while` condition up after the keyword.
    if seen == 1 {
      leads_while = kind == Keyword && word == "while"
    } else if seen == 2 && leads_while {
      hang = facts.column(token.start) - facts.indent
    }
    brace = false
    let mut i = token.start
    while i < token.end {
      let c = text[i]
      if level > 0 && level <= 64 && ((strings >> (level - 1)) & 1UL) == 1UL {
        // In a string, only its closing quote and `\{` matter.
        if kind is (String | Regexp) && c == '"' {
          level -= 1
        } else if kind == Escape && c == '\\' {
          if text.get(i + 1) == Some('{') {
            if level < 64 {
              strings = strings & (1UL << level).lnot()
            }
            level += 1
          }
          i += 2
          continue
        }
        i += 1
        continue
      }
      match kind {
        // An interpolation's closing `}`.
        Escape => if c == '}' && level > 0 { level -= 1 }
        String | Regexp if raw_marker(text, i) => {
          if level == 0 {
            raw = i
          }
          break
        }
        // `"` opens a string (after a `b` or `re` in the same token).
        String | Regexp if c == '"' => {
          if level < 64 {
            strings = strings | (1UL << level)
          }
          level += 1
        }
        // A character literal: skip to its closing `'`.
        String if c == '\'' => {
          i += 1
          while i < token.end && text[i] != '\'' {
            i += if text[i] == '\\' { 2 } else { 1 }
          }
        }
        Punctuation if level == 0 => {
          brace = c == '{'
          match c {
            '(' | '[' | '{' => {
              frames = frames.prepend(facts.indent)
              depth += 1
            }
            ')' | ']' | '}' =>
              if frames is More(_, tail~) {
                frames = tail
                depth -= 1
              }
            _ => ()
          }
        }
        _ => ()
      }
      i += 1
    }
    if raw >= 0 {
      break
    }
  }
  guard code else {
    return if layout.block < 0 { layout } else { { ..layout, block: -1, } }
  }
  // The expression this line continues, if any.
  let pending = layout.statement >= 0 && depth >= layout.inside
  // A block that ends it, as `{` ends a condition, belongs to its first
  // line: the block's body and `}` go by the `if`.
  let ends = pending && brace && depth == layout.inside + 1
  if ends && frames is More(_, tail~) {
    frames = tail.prepend(layout.statement)
  }
  let continued = if last is Assignment {
    facts.indent + config.unit
  } else {
    -1
  }
  let (statement, inside, hang) = if ends {
    (-1, 0, 0)
  } else if pending && (last is Binary || depth > layout.inside) {
    (layout.statement, layout.inside, layout.hang)
  } else if last is Binary {
    (facts.indent, depth, hang)
  } else {
    (-1, 0, 0)
  }
  let block = if raw < 0 {
    -1
  } else if raw == facts.tokens[0].start {
    facts.indent
  } else {
    facts.indent + config.unit
  }
  if physical_equal(frames, layout.frames) &&
    continued == layout.continued &&
    statement == layout.statement &&
    inside == layout.inside &&
    hang == layout.hang &&
    block == layout.block {
    layout
  } else {
    { frames, depth, continued, statement, inside, hang, block, }
  }
}

///|
fn suggest(
  layout : Layout,
  target : @syntax.Target,
  config : @syntax.IndentConfig,
) -> @syntax.Indent {
  let after = target.after
  // Closers that touch dedent to the line of the outermost one.
  if after is [')' | ']' | '}', ..] {
    let mut column = config.base
    let mut rest = layout.frames
    for i = 0; i < after.length() && after[i] is (')' | ']' | '}'); i = i + 1 {
      guard rest is More(base, tail~) else { break }
      column = base
      rest = tail
    }
    return Column(column)
  }
  if layout.block >= 0 && (after.length() == 0 || raw_marker(after, 0)) {
    return Column(layout.block)
  }
  if layout.continued >= 0 {
    return Column(layout.continued)
  }
  let nested = match layout.frames {
    More(base, ..) => base + config.unit
    Empty => config.base
  }
  // A later line of an expression that spans lines.
  if layout.statement >= 0 && layout.depth == layout.inside {
    let column = layout.statement + layout.hang
    if column > nested {
      return Column(column)
    }
  }
  Column(nested)
}
