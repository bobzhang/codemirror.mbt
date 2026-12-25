// The whole-document fold pass: every range a document can fold, from one
// pass of its tokenizer, as the language's fold rules
// (`@syntax.Tokenizer::folding`) describe them.

///|
/// What a range folds.
#derive(Eq, Compare, Hash, Debug)
pub(all) enum Kind {
  /// The text between a pair of brackets.
  Brackets
  /// The text of a block comment, between its delimiters.
  BlockComment
  /// A run of line comments, after its first line.
  LineComments
  /// A region between marker comments, after its opening line.
  Region
  /// The lines indented deeper than a line, after it.
  Indentation
  /// A section of Markdown or Typst, after its heading.
  Heading
  /// A declaration's body, as the language's outline
  /// (`@syntax.FoldRule::Outline`) finds it.
  Declaration
  /// A multi-line string, after the line it follows or starts on, as the
  /// language's outline finds it: MoonBit's `#|` and `$|` blocks.
  String
}

///|
/// A foldable range: folding it hides the text from `from` to `to`, which
/// are on different lines. For brackets and block comments, the range lies
/// between the delimiters, as CodeMirror 5's finders give it; the other
/// kinds run from the end of their first line to the end of their last.
#derive(Eq, Debug)
pub(all) struct Range {
  kind : Kind
  from : Pos
  to : Pos
}

///|
/// The fold ranges of a document, sorted by where they start (the outer
/// one first when two start together) and properly nested: two ranges are
/// disjoint, or one contains the other.
pub struct Folds {
  ranges : Array[Range]
  /// How many ranges were found before the cap (`collect`'s `limit`).
  total : Int32
}

///|
/// Builds the fold ranges of a document fed to it line by line, as a
/// highlighter tokenizes it: `push` each line with the sink that tokenized
/// it, then `finish`. Embedded languages fold by their own rules, each
/// block of them (consecutive lines embedding the same language) apart,
/// and their ranges are in the document's offsets too.
pub struct Builder {
  priv pairs : Array[(UInt16, UInt16)]
  priv comments : Array[Comment]
  priv tab_size : Int32
  /// How many embeddings deep this builder's language is: 0 for the
  /// document's own.
  priv depth : Int32
  /// The first line this builder was fed.
  priv first : Int32
  priv mut line : Int32
  /// Where the current line's text starts in the document's line.
  priv mut shift : Int32
  /// The block of an embedded language that ran to the end of the last
  /// line, which the next line may continue.
  priv mut child : Child?
  /// The open brackets: which pair, and where.
  priv open : Array[(Int32, Pos)]
  /// The open block comment: which, how deeply nested, and where its text
  /// starts.
  priv mut comment : (Comment, Int32, Pos)?
  priv found : Array[Range]
  /// Where each line's text ends, from line `first` on.
  priv ends : Array[Int32]
  priv lines : LineRules
  /// The language's outline pass, and the lines it reads: each line's text
  /// and where it starts in the document's line.
  priv outline : @syntax.Outline?
  priv texts : Array[StringView]
  priv shifts : Array[Int32]
}

///|
/// A block of an embedded language: its tokenizer's name and its builder.
priv struct Child {
  name : String
  builder : Builder
}

///|
/// Where line `line`'s text ends.
fn Builder::end_of(self : Builder, line : Int32) -> Int32 {
  self.ends[line - self.first]
}

///|
/// A builder for a document in a language with `rules`
/// (`@syntax.Tokenizer::folding`), with tabs `tab_size` columns wide.
#alias(new, pending_deprecated="Use `Builder(...)` instead")
pub fn Builder::Builder(
  rules : ReadOnlyArray[@syntax.FoldRule],
  tab_size~ : Int32 = 4,
) -> Builder {
  Builder::start(rules, tab_size, 0, 0)
}

///|
fn Builder::start(
  rules : ReadOnlyArray[@syntax.FoldRule],
  tab_size : Int32,
  depth : Int32,
  first : Int32,
) -> Builder {
  guard tab_size > 0 else { abort("tab size must be positive") }
  let pairs = []
  let comments = []
  let lines = LineRules::new()
  let mut outline = None
  for rule in rules {
    match rule {
      Outline(pass) => outline = Some(pass)
      LineComments(prefix, docs~) => {
        guard prefix != "" else { abort("empty line comment prefix") }
        lines.comments.push((prefix, docs))
      }
      Regions(prefix~, start~, end~) => {
        guard start != "" && end != "" else { abort("empty region marker") }
        lines.regions.push({ prefix, start, end, })
      }
      Indentation => lines.indentation = true
      Headings(marker~, underlined~) => {
        guard marker.to_int() < 0x80 else {
          abort("a heading marker must be ASCII: \{marker}")
        }
        lines.headings = Some({
          marker: marker.to_int().to_uint16(),
          underlined,
        })
      }
      Brackets(chars) => {
        guard chars.length() % 2 == 0 else {
          abort("bracket pairs need an even number of characters: \{chars}")
        }
        for i = 0; i < chars.length(); i = i + 2 {
          pairs.push((chars[i], chars[i + 1]))
        }
      }
      BlockComments(start, end, nested~) => {
        guard start != "" && end != "" else {
          abort("empty block comment delimiter")
        }
        comments.push({ start, end, nested, })
      }
    }
  }
  {
    pairs,
    comments,
    tab_size,
    depth,
    first,
    line: first,
    shift: 0,
    child: None,
    open: [],
    comment: None,
    found: [],
    ends: [],
    lines,
    outline,
    texts: [],
    shifts: [],
  }
}

///|
/// Feed the next line, `text`, with the sink that tokenized it (before it
/// is cleared). For folds in embedded languages, the sink must record its
/// `embed` calls: make it with `TokenSink::new(.., embeddings=true)`.
pub fn Builder::push(
  self : Builder,
  text : StringView,
  sink : @syntax.TokenSink,
) -> Unit {
  self.feed(text, 0, text.length(), sink.tokens(), sink.embeddings())
}

///|
/// Feed the slice `start..end` of the document's line `text` as this
/// builder's next line: `tokens` and `embeddings` are the whole line's.
fn Builder::feed(
  self : Builder,
  text : StringView,
  start : Int32,
  end : Int32,
  tokens : ArrayView[@syntax.Token],
  embeddings : ArrayView[@syntax.Embedding],
) -> Unit {
  let line = self.line
  // The blocks this builder's language embeds on this line.
  let inner = []
  for e in embeddings {
    if e.depth == self.depth && start <= e.start && e.end <= end {
      inner.push(e)
    }
  }
  let embedded = []
  for e in inner {
    if e.end > e.start {
      embedded.push((e.start - start, e.end - start))
    }
  }
  // The tokens over this builder's slice, in its offsets, clipped where the
  // sink merged a token across the slice's edge.
  let own = if start == 0 && self.depth == 0 {
    tokens
  } else {
    let clipped = []
    for t in tokens {
      let from = t.start.max(start)
      let to = t.end.min(end)
      if from < to {
        clipped.push({ ..t, start: from - start, end: to - start, })
      }
    }
    clipped[:]
  }
  self.shift = start
  if self.outline is Some(_) {
    self.texts.push(text[start:end])
    self.shifts.push(start)
  }
  self.push_facts(
    @syntax.LineFacts::new(
      text[start:end],
      own,
      tab_size=self.tab_size,
      embedded=embedded[:],
    ),
  )
  // A block that ran to the end of the line before continues into this
  // line's first embedded slice, if in the same language. A host that skips
  // blank lines inside a block keeps it open across them. Every other slice
  // starts a block, and only one that runs to the end of the line can go on.
  let carried = self.child
  self.child = None
  if inner.is_empty() {
    if carried is Some(c) {
      if first_text(text[start:end]) == end - start {
        c.builder.feed(text, end, end, [], [])
        self.child = Some(c)
      } else {
        self.found.append(c.builder.close())
      }
    }
    return
  }
  let mut carried = carried
  for i, e in inner {
    let name = e.tokenizer.name
    let child = match carried {
      Some(c) if i == 0 && c.name == name => {
        carried = None
        c
      }
      _ =>
        {
          name,
          builder: Builder::start(
            e.tokenizer.folding(),
            self.tab_size,
            self.depth + 1,
            line,
          ),
        }
    }
    child.builder.feed(text, e.start, e.end, tokens, embeddings)
    if i == inner.length() - 1 && e.end == end {
      self.child = Some(child)
    } else {
      self.found.append(child.builder.close())
    }
  }
  if carried is Some(c) {
    self.found.append(c.builder.close())
  }
}

///|
/// What this builder found, its embedded blocks included, once its lines
/// are all fed.
fn Builder::close(self : Builder) -> Array[Range] {
  self.finish_lines()
  if self.child is Some(c) {
    self.found.append(c.builder.close())
    self.child = None
  }
  if self.outline is Some(outline) {
    self.apply(outline)
  }
  self.found
}

///|
/// Add the folds `outline` finds, and drop each other range that reaches
/// into one's header lines without lying inside it or containing it whole.
fn Builder::apply(self : Builder, outline : @syntax.Outline) -> Unit {
  let first = self.first
  let at = (line : Int32, ch : Int32) => {
    Pos::new(line + first, ch + self.shifts[line])
  }
  // What each fold keeps visible and hides: its header line, and its range.
  let spans : Array[(Int32, Range)] = []
  for fold in (outline.find)(self.texts[:]) {
    match fold {
      Body(header~, from=(from, from_ch), to=(to, to_ch)) =>
        spans.push(
          (
            header + first,
            { kind: Declaration, from: at(from, from_ch), to: at(to, to_ch), },
          ),
        )
      Comments(first=from, last~) =>
        spans.push((from + first, self.whole_lines(LineComments, from, last)))
      Strings(first=from, last~) =>
        spans.push((from + first, self.whole_lines(String, from, last)))
    }
  }
  // A string in a declaration's header, such as a default argument, stays
  // open: folding it would hide part of the header.
  let bodies = spans.filter(s => s.1.kind is Declaration)
  spans.retain(s => {
    !(s.1.kind is String) ||
    !bodies.any(b => b.0 <= s.1.from.line && s.1.from < b.1.from)
  })
  // Sorted by header, with the furthest end so far, to find the spans a
  // range overlaps without reading them all.
  spans.sort_by((a, b) => Compare::compare(a.0, b.0))
  // A block of code embedded in a string is carried across the blank lines
  // after it, so its ranges can run on past the string over them: they end
  // with the string instead.
  let strings = spans.filter(s => s.1.kind is String).map(s => s.1)
  let blank_after = (string : Range, last : Int32) => {
    for line in (string.to.line + 1)..<=last {
      let text = self.texts[line - first]
      if first_text(text) != text.length() {
        return false
      }
    }
    true
  }
  for k, r in self.found {
    let j = match
      strings.binary_search_by(s => if s.from <= r.from { -1 } else { 1 }) {
      Ok(i) | Err(i) => i - 1
    }
    guard j >= 0 else { continue }
    let string = strings[j]
    if r.from < string.to && string.to < r.to && blank_after(string, r.to.line) {
      self.found[k] = { ..r, to: string.to, }
    }
  }
  let reach : Array[Pos] = []
  for span in spans {
    let end = span.1.to
    reach.push(
      match reach.last() {
        Some(far) if far > end => far
        _ => end
      },
    )
  }
  // A range overlaps a span when it reaches the header's line and starts
  // before the fold ends. It stays if, for each span it overlaps, it lies
  // inside the fold (past a comment run's first line, or within a body,
  // though not the body itself) or holds it whole, header and all.
  let keeps = (r : Range) => {
    let mut i = match
      reach.binary_search_by(far => if far > r.from { 1 } else { -1 }) {
      Ok(i) | Err(i) => i
    }
    while i < spans.length() && spans[i].0 <= r.to.line {
      let (header, fold) = spans[i]
      i += 1
      guard r.from < fold.to else { continue }
      // A string keeps no header of its own: only a range that crosses it,
      // or folds just what it folds, goes.
      if fold.kind is String {
        if (r.from < fold.from && fold.from < r.to && r.to < fold.to) ||
          (fold.from < r.from && fold.to < r.to) ||
          (r.from == fold.from && r.to == fold.to) {
          return false
        }
        continue
      }
      let inside = if fold.kind is LineComments {
        r.from.line > fold.from.line && r.to.line <= fold.to.line
      } else {
        fold.from <= r.from && r.to <= fold.to && r != { ..fold, kind: r.kind, }
      }
      let around = r.from.line < header && r.to >= fold.to
      if !(inside || around) {
        return false
      }
    }
    true
  }
  self.found.retain(keeps)
  for span in spans {
    if span.1.to.line > span.1.from.line {
      self.found.push(span.1)
    }
  }
}

///|
/// A fold of whole lines, relative to this builder's first line: from the
/// end of line `from` to the end of line `last`.
fn Builder::whole_lines(
  self : Builder,
  kind : Kind,
  from : Int32,
  last : Int32,
) -> Range {
  let first = self.first
  {
    kind,
    from: Pos::new(from + first, self.end_of(from + first)),
    to: Pos::new(last + first, self.end_of(last + first)),
  }
}

///|
/// Read this builder's next line.
fn Builder::push_facts(self : Builder, facts : @syntax.LineFacts) -> Unit {
  let line = self.line
  self.line += 1
  let text = facts.text
  let tokens = facts.tokens
  let shift = self.shift
  self.ends.push(shift + text.length())
  self.line_rules(line, facts, in_comment=self.comment is Some(_))
  // Brackets in punctuation tokens: not in comments, strings, quoted names,
  // interpolation delimiters or embedded languages (whose tokens `facts`
  // leaves out).
  if self.pairs.length() > 0 {
    for bracket in facts.structural() {
      let (at, c) = bracket
      self.bracket(c, Pos::new(line, shift + at))
    }
  }
  // Block comments: one starts where a comment token starts with its
  // opening delimiter (or where one ends inside a comment token), and ends
  // at its closing delimiter, or the one that balances it when nested. A
  // token of another kind ends it unclosed (the tokenizer left it), so it
  // folds nothing.
  if self.comments.length() > 0 {
    for token in tokens {
      guard token.tag.token_type() is Comment else {
        self.comment = None
        continue
      }
      let mut i = token.start
      let mut may_open = true
      while i < token.end {
        match self.comment {
          None => {
            guard may_open && self.opening(text, i) is Some(c) else { break }
            i += c.start.length()
            self.comment = Some((c, 1, Pos::new(line, shift + i)))
          }
          Some((c, depth, from)) =>
            if c.nested && starts_with(text, i, c.start) {
              self.comment = Some((c, depth + 1, from))
              i += c.start.length()
            } else if starts_with(text, i, c.end) {
              if depth > 1 {
                self.comment = Some((c, depth - 1, from))
              } else {
                if line > from.line {
                  self.found.push({
                    kind: BlockComment,
                    from,
                    to: Pos::new(line, shift + i),
                  })
                }
                self.comment = None
                may_open = true
              }
              i += c.end.length()
              continue
            } else {
              i += 1
            }
        }
        may_open = false
      }
    }
  }
}

///|
/// A block comment's delimiters.
priv struct Comment {
  start : String
  end : String
  nested : Bool
}

///|
/// The block comment whose opening delimiter is at `at`, if any.
fn Builder::opening(self : Builder, text : StringView, at : Int32) -> Comment? {
  for c in self.comments {
    if starts_with(text, at, c.start) {
      return Some(c)
    }
  }
  None
}

///|
/// Whether `text` has `prefix` at offset `at`.
fn starts_with(text : StringView, at : Int32, prefix : String) -> Bool {
  if at < 0 || at + prefix.length() > text.length() {
    return false
  }
  for j in 0..<prefix.length() {
    if text[at + j] != prefix[j] {
      return false
    }
  }
  true
}

///|
/// A character outside comments and strings at `at`: an opening bracket
/// opens; a closing one closes the innermost open bracket of its pair,
/// dropping any opened after it, or is ignored when none is open.
fn Builder::bracket(self : Builder, c : UInt16, at : Pos) -> Unit {
  for p, pair in self.pairs {
    if c == pair.0 {
      self.open.push((p, at))
      return
    }
    if c == pair.1 {
      for k = self.open.length() - 1; k >= 0; k = k - 1 {
        let (q, from) = self.open[k]
        if q == p {
          self.open.truncate(k)
          self.lines.close_bracket(at, k)
          if at.line > from.line {
            self.found.push({
              kind: Brackets,
              from: Pos::new(from.line, from.ch + 1),
              to: at,
            })
          }
          return
        }
      }
      return
    }
  }
}

///|
/// The document's fold ranges, at most `limit` of them: past it, the
/// shallowest are kept (then the first), so a kept range's ancestors are
/// kept too. Brackets and comments still open at the end fold nothing.
pub fn Builder::finish(self : Builder, limit~ : Int32 = 5000) -> Folds {
  let ranges = nest(self.close())
  let total = ranges.length()
  guard total > limit else { return { ranges, total, } }
  let depth = depths(ranges)
  let order = Array::makei(total, i => i)
  order.sort_by((a, b) => {
    match depth[a].compare(depth[b]) {
      0 => a.compare(b)
      c => c
    }
  })
  let keep = order[:limit.max(0)].to_owned()
  keep.sort()
  { ranges: keep.map(i => ranges[i]), total, }
}

///|
/// `ranges` sorted by start (the longer first when two start together),
/// without duplicates, and properly nested: of two that cross, a region
/// wins, else the one that starts first.
fn nest(ranges : Array[Range]) -> Array[Range] {
  // Regions are written by hand, so they win: first nest them, then drop
  // what crosses one.
  let regions = nest_sorted(ranges.filter(r => r.kind is Region))
  let crosses = (r : Range) => {
    regions.any(g => {
      (g.from < r.from && r.from < g.to && g.to < r.to) ||
      (r.from < g.from && g.from < r.to && r.to < g.to)
    })
  }
  nest_sorted(
    [..regions, ..ranges.filter(r => !(r.kind is Region) && !crosses(r))],
  )
}

///|
/// `ranges` sorted, without duplicates, and without any that crosses one
/// that starts before it.
fn nest_sorted(ranges : Array[Range]) -> Array[Range] {
  let sorted = ranges.copy()
  sorted.sort_by((a, b) => {
    match Compare::compare(a.from, b.from) {
      0 => Compare::compare(b.to, a.to)
      c => c
    }
  })
  let out : Array[Range] = []
  // The ends of the open ranges, outermost first.
  let ends : Array[Pos] = []
  for r in sorted {
    while ends.last() is Some(end) && end <= r.from {
      ends.unsafe_pop() |> ignore
    }
    if out.last() is Some(last) && last.from == r.from && last.to == r.to {
      continue
    }
    match ends.last() {
      Some(end) if r.to > end => continue
      _ => ()
    }
    out.push(r)
    ends.push(r.to)
  }
  out
}

///|
/// How many ranges contain each of `ranges` (sorted and nested).
fn depths(ranges : Array[Range]) -> Array[Int32] {
  let ends : Array[Pos] = []
  ranges.map(r => {
    while ends.last() is Some(end) && end <= r.from {
      ends.unsafe_pop() |> ignore
    }
    let depth = ends.length()
    ends.push(r.to)
    depth
  })
}

///|
/// The fold ranges of a document, `text`, tokenized with `tokenizer` (and
/// its fold rules), with tabs `tab_size` columns wide for `Indentation`.
/// At most `limit` ranges are kept: see `Builder::finish`.
pub fn collect(
  tokenizer : @syntax.Tokenizer,
  text : String,
  tab_size~ : Int32 = 4,
  limit~ : Int32 = 5000,
) -> Folds {
  let lines = @syntax.lines(text)
  let builder = Builder::new(tokenizer.folding(), tab_size~)
  let mut current = 0
  let sink = @syntax.TokenSink::new(Repair, embeddings=true, next_line=n => {
    lines.get(current + n)
  })
  let mut state = tokenizer.initial
  for i, line in lines {
    current = i
    state = tokenizer.tokenize_line(line, state, sink)
    builder.push(line, sink)
    sink.clear()
  }
  builder.finish(limit~)
}

///|
/// A fold in whole lines, as an editor that folds lines shows it: line
/// `start` stays visible, and the lines after it, through `end`, are
/// hidden.
#derive(Eq, Debug)
pub(all) struct LineRange {
  kind : Kind
  start : Int32
  end : Int32
}

///|
/// The ranges in whole lines (`text` gives a line's text). A range ends on
/// the line before its end when only whitespace precedes its end there, or,
/// for brackets, bodies and sections that end at a closing bracket,
/// whitespace and closing brackets: a closing
/// bracket starting a line stays visible, and so does `}).next(x => {`,
/// where the next fold starts. Else it ends on that line: a comment run or
/// a string keeps its first line visible and hides the rest, its last line
/// included.
/// Ranges that would hide nothing, start on a line where an earlier one
/// starts, or cross an earlier one are left out.
pub fn Folds::lines(
  self : Folds,
  text : (Int32) -> StringView,
) -> Array[LineRange] {
  let out : Array[LineRange] = []
  let ends : Array[Int32] = []
  for r in self.ranges {
    let line = text(r.to.line)
    // A section inside brackets ends where they do, and so in whole lines
    // too. Any other runs to the end of its last line.
    let closers = r.kind is (Brackets | Declaration) ||
      (
        r.kind is Heading &&
        r.to.ch < line.length() &&
        line[r.to.ch] is (')' | ']' | '}')
      )
    let mut code = false
    for i in 0..<r.to.ch.min(line.length()) {
      let c = line[i]
      if !(is_space(c) || (closers && c is (')' | ']' | '}'))) {
        code = true
        break
      }
    }
    let end = if code { r.to.line } else { r.to.line - 1 }
    let start = r.from.line
    guard end > start else { continue }
    while ends.last() is Some(e) && e < start {
      ends.unsafe_pop() |> ignore
    }
    if out.last() is Some(last) && last.start == start {
      continue
    }
    match ends.last() {
      Some(e) if end > e => continue
      _ => ()
    }
    out.push({ kind: r.kind, start, end, })
    ends.push(end)
  }
  out
}

///|
/// JavaScript's `\s`, less line terminators.
fn is_space(c : UInt16) -> Bool {
  c is ('\t' | '\u{0B}' | '\u{0C}' | ' ' | '\u{A0}' | '\u{1680}') ||
  c is ('\u{2000}'..<='\u{200A}') ||
  c is ('\u{202F}' | '\u{205F}' | '\u{3000}' | '\u{FEFF}')
}
