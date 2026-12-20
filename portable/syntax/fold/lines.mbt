// The fold rules read line by line: runs of line comments, regions between
// marker comments, indentation and Markdown headings.

///|
/// A region's markers (`@syntax.FoldRule::Regions`).
priv struct Markers {
  prefix : String
  start : String
  end : String
}

///|
/// The line rules of a language, and what they have seen so far.
priv struct LineRules {
  /// Line comment prefixes, with the doc comment prefix each leaves out.
  comments : Array[(String, String?)]
  regions : Array[Markers]
  mut indentation : Bool
  mut headings : Bool
  /// The current run of line comments: its prefix, first and last line.
  mut run : (String, Int32, Int32)?
  /// The open regions, innermost last: which markers, and the line.
  open_regions : Array[(Int32, Int32)]
  /// The lines whose fold by indentation is still open, deepest last:
  /// line and indentation.
  indented : Array[(Int32, Int32)]
  /// The last line that is not blank.
  mut last_text : Int32
  /// For each line: the number of `#`s it starts with when the tokenizer
  /// marks it a heading from its start, else 0.
  hashes : Array[Int32]
  /// For each line: 1 or 2 when it is a heading underline of `=` or `-`
  /// that the tokenizer marks a heading from its start, else 0.
  underlines : Array[Int32]
}

///|
fn LineRules::new() -> LineRules {
  {
    comments: [],
    regions: [],
    indentation: false,
    headings: false,
    run: None,
    open_regions: [],
    indented: [],
    last_text: -1,
    hashes: [],
    underlines: [],
  }
}

///|
/// The offset of the first character of `text` that is not a space.
fn first_text(text : StringView) -> Int32 {
  let mut i = 0
  while i < text.length() && is_space(text[i]) {
    i += 1
  }
  i
}

///|
/// The token that holds offset `at`, if any.
fn token_at(tokens : ArrayView[@syntax.Token], at : Int32) -> @syntax.Token? {
  for token in tokens {
    if token.start <= at && at < token.end {
      return Some(token)
    }
    if token.start > at {
      break
    }
  }
  None
}

///|
/// Whether the line from `at` on holds only comments and spaces.
fn only_comments(facts : @syntax.LineFacts, at : Int32) -> Bool {
  let text = facts.text
  let mut i = at
  for token in facts.tokens {
    if token.end <= at {
      continue
    }
    for j in i..<token.start {
      if !is_space(text[j]) {
        return false
      }
    }
    guard token.tag.token_type() is Comment else { return false }
    i = token.end
  }
  for j in i..<text.length() {
    if !is_space(text[j]) {
      return false
    }
  }
  true
}

///|
fn is_word(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_')
}

///|
/// Whether `text` holds the marker `word` after `prefix` at `at` and
/// optional spaces, as a whole word.
fn marker(
  text : StringView,
  at : Int32,
  prefix : String,
  word : String,
) -> Bool {
  guard starts_with(text, at, prefix) else { return false }
  let mut i = at + prefix.length()
  while i < text.length() && text[i] is (' ' | '\t') {
    i += 1
  }
  guard starts_with(text, i, word) else { return false }
  let after = i + word.length()
  after == text.length() || !(is_word(text[after - 1]) && is_word(text[after]))
}

///|
/// Read line `line` for the line rules. `in_comment`: whether it starts
/// inside a block comment.
fn Builder::line_rules(
  self : Builder,
  line : Int32,
  facts : @syntax.LineFacts,
  in_comment~ : Bool,
) -> Unit {
  let rules = self.lines
  let text = facts.text
  let at = first_text(text)
  // What the line's text starts in: none for a blank line, or one whose text
  // an embedded language tokenized.
  let first = token_at(facts.tokens, at).map(t => t.tag.token_type())
  let commented = first is Some(Comment)
  // Region markers: a line of its own, in a comment (or a directive, as
  // C#'s `#region` is).
  let mut is_marker = false
  if !in_comment && first is Some(Comment | Meta) {
    for m, markers in rules.regions {
      if marker(text, at, markers.prefix, markers.start) {
        rules.open_regions.push((m, line))
        is_marker = true
        break
      }
      if marker(text, at, markers.prefix, markers.end) {
        is_marker = true
        for k = rules.open_regions.length() - 1; k >= 0; k = k - 1 {
          let (open, from) = rules.open_regions[k]
          if open == m {
            rules.open_regions.truncate(k)
            self.found.push({
              kind: Region,
              from: Pos::new(from, self.end_of(from)),
              to: Pos::new(line, self.shift + text.length()),
            })
            break
          }
        }
        break
      }
    }
  }
  // Runs of line comments.
  let mut prefix = None
  if !in_comment && !is_marker && commented && only_comments(facts, at) {
    for comment in rules.comments {
      let (p, docs) = comment
      if starts_with(text, at, p) &&
        !(docs is Some(d) && starts_with(text, at, d)) {
        prefix = Some(p)
        break
      }
    }
  }
  match (rules.run, prefix) {
    (Some((p, from, last)), Some(q)) if p == q && last == line - 1 =>
      rules.run = Some((p, from, line))
    (run, next) => {
      if run is Some((_, from, last)) {
        self.comment_run(from, last)
      }
      rules.run = next.map(p => (p, line, line))
    }
  }
  // Indentation, as CodeMirror 5 measures it: blank lines and lines that
  // start with a comment do not count.
  let counts = !facts.blank && !commented && !in_comment
  if rules.indentation && counts {
    while rules.indented.last() is Some((from, indent)) &&
          indent >= facts.indent {
      rules.indented.unsafe_pop() |> ignore
      self.indented(from, rules.last_text)
    }
    rules.indented.push((line, facts.indent))
  }
  if counts {
    rules.last_text = line
  }
  // Headings.
  if rules.headings {
    let heading = at == 0 && first is Some(Heading)
    let mut hashes = 0
    while heading && hashes < text.length() && text[hashes] == '#' {
      hashes += 1
    }
    rules.hashes.push(hashes)
    let mut n = 0
    while heading && n < text.length() && text[n] is ('=' | '-') {
      n += 1
    }
    let underline = n > 0 && first_text(text[n:]) == text.length() - n
    rules.underlines.push(
      match (underline, text) {
        (true, ['=', ..]) => 1
        (true, _) => 2
        _ => 0
      },
    )
  }
}

///|
fn Builder::comment_run(self : Builder, from : Int32, last : Int32) -> Unit {
  if last > from {
    self.found.push({
      kind: LineComments,
      from: Pos::new(from, self.end_of(from)),
      to: Pos::new(last, self.end_of(last)),
    })
  }
}

///|
fn Builder::indented(self : Builder, from : Int32, last : Int32) -> Unit {
  if last > from {
    self.found.push({
      kind: Indentation,
      from: Pos::new(from, self.end_of(from)),
      to: Pos::new(last, self.end_of(last)),
    })
  }
}

///|
/// Close what the line rules leave open at the end of the document.
fn Builder::finish_lines(self : Builder) -> Unit {
  let rules = self.lines
  if rules.run is Some((_, from, last)) {
    self.comment_run(from, last)
    rules.run = None
  }
  while rules.indented.pop() is Some((from, _)) {
    self.indented(from, rules.last_text)
  }
  if rules.headings {
    self.sections()
  }
}

///|
/// The Markdown sections, as CodeMirror 5's markdown fold finds them: a
/// heading's section runs to the line before the next heading of its level
/// or a higher one, or to the end.
fn Builder::sections(self : Builder) -> Unit {
  let rules = self.lines
  let first = self.first
  let lines = first + self.ends.length()
  let level = (line : Int32) => {
    let i = line - first
    if rules.hashes[i] > 0 {
      rules.hashes[i]
    } else if line + 1 < lines && rules.underlines[i + 1] > 0 {
      rules.underlines[i + 1]
    } else {
      0
    }
  }
  let open : Array[(Int32, Int32)] = []
  let close = (from : Int32, last : Int32) => {
    if last > from {
      self.found.push({
        kind: Heading,
        from: Pos::new(from, self.end_of(from)),
        to: Pos::new(last, self.end_of(last)),
      })
    }
  }
  for line in first..<lines {
    let l = level(line)
    if l == 0 {
      continue
    }
    while open.last() is Some((from, k)) && k >= l {
      open.unsafe_pop() |> ignore
      close(from, line - 1)
    }
    open.push((line, l))
  }
  while open.pop() is Some((from, _)) {
    close(from, lines - 1)
  }
}
