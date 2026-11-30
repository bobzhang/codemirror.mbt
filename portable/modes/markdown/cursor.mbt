///|
priv struct Cursor[T] {
  mut string : StringView
  host_line : (() -> String)?
  line_start : Int32
  mut pos : Int32
  mut start : Int32
  visual_column : (Int32) -> Int32
  lookahead : () -> Lookahead
  is_blank : () -> Bool
  has_link_definition : () -> Bool
  next_heading : () -> Int32?
  delegate : (T, Int32, Int32) -> (Int32, Int32, String?)
}

///|
fn[T] Cursor::column(self : Cursor[T]) -> Int32 {
  (self.visual_column)(self.start)
}

///|
fn[T] Cursor::read_child(self : Cursor[T], child : T) -> String? {
  let (start, end, style) = (self.delegate)(child, self.start, self.pos)
  if self.host_line is Some(current_line) {
    self.string = current_line()[:]
  }
  self.start = start
  self.pos = end
  style
}

///|
fn slice_index(text : StringView, offset : Int32) -> Int32 {
  if offset < 0 {
    (text.length() + offset).max(0)
  } else {
    offset.min(text.length())
  }
}

///|
fn[T] Cursor::char_at(self : Cursor[T], i : Int32) -> String {
  if i < 0 || i >= self.string.length() {
    ""
  } else {
    self.string.unsafe_view(start=i, end=i + 1).to_owned()
  }
}

///|
fn[T] Cursor::peek(self : Cursor[T]) -> String? {
  if self.pos >= self.string.length() {
    None
  } else {
    Some(self.char_at(self.pos))
  }
}

///|
fn[T] Cursor::next(self : Cursor[T]) -> String? {
  let c = self.peek()
  if c is Some(_) {
    self.pos += 1
  }
  c
}

///|
fn[T] Cursor::eat(self : Cursor[T], ch : String) -> String? {
  if self.peek() == Some(ch) {
    self.pos += 1
    Some(ch)
  } else {
    None
  }
}

///|
fn[T] Cursor::eat_while(self : Cursor[T], ch : String) -> Bool {
  let start = self.pos
  while self.eat(ch) is Some(_) {
    ()
  }
  self.pos != start
}

///|
fn[T] Cursor::eat_space(self : Cursor[T]) -> Bool {
  let from = self.pos
  if from >= 0 && from < self.string.length() {
    self.pos = @lexer.take_while_view(self.string, from, @tokenizer.is_space)
  }
  self.pos != from
}

///|
fn[T] Cursor::current(self : Cursor[T]) -> String {
  @lexer.token_view(self.string, self.start, self.pos).to_owned()
}

///|
fn[T] Cursor::skip_to_end(self : Cursor[T]) -> Unit {
  self.pos = self.string.length()
}

///|
fn[T] Cursor::back_up(self : Cursor[T], n : Int32) -> Unit {
  self.pos -= n
}

///|
fn[T] Cursor::find_gt(self : Cursor[T]) -> Int32 {
  let from = self.pos.max(0).min(self.string.length())
  self.string
  .unsafe_view(start=from, end=self.string.length())
  .find_code_unit('>')
  .map(i => from + i)
  .unwrap_or(-1)
}

///|
fn[T] Cursor::match_str(self : Cursor[T], text : String) -> Bool {
  let from = slice_index(self.string, self.pos)
  let end = slice_index(self.string, self.pos + text.length())
  if end - from == text.length() &&
    self.string.unsafe_view(start=from, end~).has_prefix(text) {
    self.pos += text.length()
    true
  } else {
    false
  }
}

///|
fn[T] Cursor::match_re(
  self : Cursor[T],
  re_ : @string.Regex,
  consume~ : Bool = true,
) -> @string.MatchResult? {
  let from = slice_index(self.string, self.pos)
  let result = re_.execute(
    self.string.unsafe_view(start=from, end=self.string.length()),
  )
  if result is Some(m) && m.before().is_empty() {
    if consume {
      self.pos += m.content().length()
    }
    result
  } else {
    None
  }
}

///|
fn[T] Cursor::matches(
  self : Cursor[T],
  re_ : @string.Regex,
  consume~ : Bool = true,
) -> Bool {
  self.match_re(re_, consume~) is Some(_)
}

///|
fn[T] Cursor::eat_text(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  let end = @lexer.take_while_view(self.string, from, c => {
    !(c
    is ('#'
    | '!'
    | '['
    | ']'
    | '*'
    | '_'
    | '\\'
    | '<'
    | '>'
    | '`'
    | ' '
    | '\u0022'
    | '\''
    | '('
    | '~'
    | ':'))
  })
  self.pos += end - from
  end != from
}

///|
fn[T] Cursor::heading(self : Cursor[T], free : Bool) -> Int32? {
  let line = self.string
  let from = slice_index(line, self.pos)
  guard line.get(from) == Some('#') else { return None }
  let end = @lexer.take_while_view(line, from + 1, c => c == '#')
  if free || end == line.length() {
    self.pos += end - from
  } else if line[end] == ' ' {
    self.pos += end - from + 1
  } else {
    return None
  }
  Some(end - from)
}

///|
fn[T] Cursor::list_marker(self : Cursor[T]) -> String? {
  let line = self.string
  let from = slice_index(line, self.pos)
  let (marker, kind) = match line.get(from) {
    Some('*' | '-' | '+') => (from + 1, "ul")
    Some('0'..<='9') => {
      let stop = @lexer.take_while_view(line, from + 1, c => c is ('0'..<='9'))
      guard line.get(stop) is Some('.' | ')') else { return None }
      (stop + 1, "ol")
    }
    _ => return None
  }
  let end = @lexer.take_while_view(line, marker, @tokenizer.is_space)
  guard end > marker else { return None }
  self.pos += end - from
  Some(kind)
}

///|
fn[T] Cursor::open_fence(self : Cursor[T]) -> (String, String)? {
  let line = self.string
  let from = slice_index(line, self.pos)
  guard line.get(from) is Some(marker) && marker is ('~' | '`') else {
    return None
  }
  let end = @lexer.take_while_view(line, from + 1, c => c == marker)
  guard end - from >= 3 else { return None }
  let language = @lexer.take_while_view(line, end, c => c is (' ' | '\t'))
  let info = @lexer.take_while_view(line, language, c => {
    @lexer.ascii_word(c) || c is ('/' | '+' | '#' | '-')
  })
  guard first_of(line, info, fence_info_delimiters) == line.length() else {
    return None
  }
  self.pos += line.length() - from
  Some(
    (
      line.unsafe_view(start=from, end~).to_owned(),
      line.unsafe_view(start=language, end=info).to_owned(),
    ),
  )
}

///|
fn[T] Cursor::horizontal_rule(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  let line = self.string
  guard line.get(from) is Some(marker) && marker is ('*' | '-' | '_') else {
    return false
  }
  guard (self.lookahead)().horizontal_rule(from) else { return false }
  self.pos += line.length() - from
  true
}

///|
fn[T] Cursor::task(self : Cursor[T], consume : Bool) -> Bool? {
  let i = slice_index(self.string, self.pos)
  let line = self.string
  guard line.get(i) == Some('[') &&
    line.get(i + 1) is Some(c) &&
    c is (' ' | 'X' | 'x') &&
    line.get(i + 2) == Some(']') &&
    line.get(i + 3) is Some(ws) &&
    @tokenizer.is_space(ws) else {
    return None
  }
  if consume {
    self.pos += 3
  }
  Some(c == ' ')
}

///|
fn is_space(ch : String) -> Bool {
  ch.get(0) is Some(c) && @tokenizer.is_space(c)
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
}

///|
fn definition_bounds(line : StringView, leading : Int32) -> (Int32, Int32)? {
  guard line.get(leading) == Some('[') else { return None }
  let from = leading + 1
  guard line.unsafe_view(start=from, end=line.length()).find_code_unit(']')
    is Some(n) &&
    n > 0 else {
    return None
  }
  let colon = from + n + 1
  guard line.get(colon) == Some(':') else { return None }
  let start = colon + 1
  Some((start, first_line_terminator(line, start)))
}

///|
fn link_definition(line : StringView) -> Bool {
  let leading = @lexer.take_while_view(line, 0, @tokenizer.is_space)
  definition_bounds(line, leading) is Some((_, end)) && end == line.length()
}

///|
let line_terminators : FixedArray[UInt16] = ['\r', '\n', 0x2028, 0x2029]

///|
let fence_info_delimiters : FixedArray[UInt16] = ['`', '\n']

///|
fn first_line_terminator(line : StringView, from : Int32) -> Int32 {
  first_of(line, from, line_terminators)
}

///|
// Each new window is at most as large as the already examined prefix, after
// the initial small window. An early match bounds the work; long runs benefit
// from the core's fast UTF-16 search primitives.
fn first_of(
  line : StringView,
  from : Int32,
  markers : FixedArray[UInt16],
) -> Int32 {
  let from = from.max(0)
  for start = from; start < line.length(); {
    let size = (start - from).max(128).min(line.length() - start)
    let end = start + size
    let mut first = end
    for marker in markers {
      let part = line.unsafe_view(start~, end=first)
      if part.find_code_unit(marker) is Some(n) {
        first = start + n
        if first == start {
          return first
        }
      }
    }
    if first < end {
      return first
    }
    continue end
  }
  line.length()
}

///|
fn[T] Cursor::continued_title(self : Cursor[T], closing : String) -> Bool {
  let marker = closing.get(0)
  let line = self.string
  let from = slice_index(line, self.pos)
  let first = @lexer.take_while_view(line, from, @tokenizer.is_space)
  let end = if line.get(first) == Some('\\') &&
    line.get(first + 1) is Some(c) &&
    dot(c) {
    first + 2
  } else {
    @lexer.take_while_view(line, first, c => Some(c) != marker && c != '\\')
  }
  // A raw callback before offset zero exposes an empty opening delimiter.
  // Its title ends with the body itself, just as an empty closing literal does.
  guard marker is Some(marker) else {
    self.pos += end - from
    return end > from
  }
  if end > first && line.get(end) == Some(marker) {
    self.pos += end + 1 - from
    return true
  }
  // The leading whitespace is greedy but may give back a unit for the
  // required title body, including when the delimiter is itself whitespace.
  for i = first; i > from; i = i - 1 {
    if line.get(i) == Some(marker) && line[i - 1] != marker {
      self.pos += i + 1 - from
      return true
    }
  }
  false
}

///|
// The first ']' or ECMAScript line terminator determines every nested label
// lookup in the intervening text. A rewind can extend the known run to its left.
fn Lookahead::label_boundary(self : Lookahead, from : Int32) -> Int32 {
  let run = scanned_run(self.line, from, self.label, c => c != ']' && dot(c))
  self.label = Some(run)
  run.1
}

///|
fn[T] Cursor::finish_link_label(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  let end = (self.lookahead)().label_boundary(from)
  guard self.string.get(end) == Some(']') else { return false }
  self.pos += end + 1 - from
  true
}

///|
fn[T] Cursor::link_body(self : Cursor[T], closing : String) -> Unit {
  let line = self.string
  let from = slice_index(line, self.pos)
  let close = closing[0]
  let open : UInt16 = if close == ')' { '(' } else { '[' }
  let ahead = (self.lookahead)()
  let cached = if close == ')' { ahead.parens } else { ahead.brackets }
  if cached is Some((origin, hits)) &&
    from >= origin &&
    from - origin < hits.length() - 2 {
    let hit = hits[from - origin]
    if hit >= 0 {
      self.pos += hit - from
      return
    }
    if hit == -1 {
      return
    }
  }
  let mut nested = false
  let mut i = from
  while i < line.length() {
    let c = line[i]
    if c == '\\' {
      guard line.get(i + 1) is Some(next) && dot(next) else { break }
      i += 2
      continue
    }
    if c == open {
      if nested {
        break
      }
      nested = true
    } else if c == close {
      if !nested {
        self.pos += i - from
        return
      }
      nested = false
    }
    i += 1
  }
  // Ordinary successful links scan only the text they consume. A long failed
  // match, however, leaves the next raw callback just one unit further along.
  if i - from >= 32 {
    let stop = (i + 1).min(line.length())
    let hits = (from, link_closers(line, from, stop, open, close))
    if close == ')' {
      ahead.parens = Some(hits)
    } else {
      ahead.brackets = Some(hits)
    }
  }
}

///|
fn indentation_width(text : StringView) -> Int32 {
  let mut width = text.length()
  for i in 0..<text.length() {
    if text[i] == '\t' {
      width += 3
    }
  }
  width
}

///|
// A horizontal rule can start in the final run of identical markers, up
// through the third from the right. A clipped buffer examines only the
// suffix after its first query. Earlier queries extend that suffix on demand.
priv struct Horizontal {
  mut next : Int32
  mut first : Int32
  mut third : Int32
  mut count : Int32
}

///|
fn Lookahead::horizontal_rule(self : Lookahead, from : Int32) -> Bool {
  let line = self.line
  let run = self.horizontal
  let marker = line[from]
  let mut head = from + 1
  while run.next > from {
    // Check the local prefix alongside the shared suffix so an early mismatch
    // returns immediately. Each additional prefix step pays for one suffix step.
    if head < run.next {
      let c = line[head]
      if c != marker && !@tokenizer.is_space(c) {
        return false
      }
      head += 1
    }
    run.next -= 1
    let i = run.next
    let c = line[i]
    if @tokenizer.is_space(c) {
      continue
    }
    if !(c is ('*' | '-' | '_')) ||
      (run.first < line.length() && c != line[run.first]) {
      run.next = 0
      break
    }
    run.first = i
    run.count += 1
    if run.count == 3 {
      run.third = i
    }
  }
  run.first <= from && from <= run.third
}

///|
priv struct Lookahead {
  line : StringView
  horizontal : Horizontal
  mut fence : FenceSuffix?
  mut label : (Int32, Int32)?
  mut spaces : (Int32, Int32)?
  mut indentation : (Int32, Int32)?
  mut parens : (Int32, FixedArray[Int32])?
  mut brackets : (Int32, FixedArray[Int32])?
}

///|
fn Lookahead::new(line : StringView) -> Lookahead {
  {
    line,
    horizontal: {
      next: line.length(),
      first: line.length(),
      third: -1,
      count: 0,
    },
    fence: None,
    label: None,
    spaces: None,
    indentation: None,
    parens: None,
    brackets: None,
  }
}

///|
fn[T] Cursor::remaining_spaces(self : Cursor[T]) -> Bool {
  let from = slice_index(self.string, self.pos)
  guard self.string.get(from) == Some(' ') else { return false }
  (self.lookahead)().space_end(from) == self.string.length()
}

///|
// Only extend the known contiguous run when a query lies outside it.
// The first rejected unit determines the result for every offset in the run.
fn scanned_run(
  line : StringView,
  from : Int32,
  previous : (Int32, Int32)?,
  accept : (UInt16) -> Bool,
) -> (Int32, Int32) {
  let (limit, next) = match previous {
    Some((start, end)) if start <= from && from <= end => return (start, end)
    Some((start, end)) if from < start => (start, end)
    _ => (line.length(), line.length())
  }
  let end = for i in from..<limit {
    if !accept(line[i]) {
      break i
    }
  } nobreak {
    next
  }
  (from, end)
}

///|
fn Lookahead::space_end(self : Lookahead, from : Int32) -> Int32 {
  let run = scanned_run(self.line, from, self.spaces, c => c == ' ')
  self.spaces = Some(run)
  run.1
}

///|
/// For each possible start, find the next closer under Markdown's one-level
/// nesting rule. 'nested' is the outcome starting inside a matched opener:
/// a second opener fails, while a closer returns to the outer state.
fn link_closers(
  line : StringView,
  from : Int32,
  stop : Int32,
  open : UInt16,
  close : UInt16,
) -> FixedArray[Int32] {
  // -1 is a proven failure; -2 needs input beyond the examined region.
  let boundary = if stop == line.length() { -1 } else { -2 }
  let hits = FixedArray::make(stop - from + 2, boundary)
  let mut nested = boundary
  let mut nested_after_next = boundary
  for j = stop - from - 1; j >= 0; j = j - 1 {
    let i = from + j
    let old_nested = nested
    let c = line[i]
    if c == close {
      hits[j] = i
      nested = hits[j + 1]
    } else if c == open {
      hits[j] = nested
      nested = -1
    } else if c == '\\' {
      if line.get(i + 1) is Some(next) && dot(next) {
        hits[j] = hits[j + 2]
        nested = nested_after_next
      } else {
        hits[j] = -1
        nested = -1
      }
    } else {
      hits[j] = hits[j + 1]
    }
    nested_after_next = old_nested
  }
  hits
}

///|
// An observed marker run and its trailing spaces. Only a syntactically valid
// closer needs to inspect the indentation to the left of its marker.
priv struct FenceSuffix {
  mut indent : Int32
  mut ascii_indent : Int32
  marker : Int32
  end : Int32
  closes : Bool
  tabs : Array[Int32] // Descending offsets in the verified indentation.
}

///|
fn Lookahead::fence_suffix(self : Lookahead, at : Int32) -> FenceSuffix {
  let line = self.line
  let marker = line[at]
  let previous = match self.fence {
    Some(saved) if saved.marker <= at && at < saved.end => return saved
    Some(saved) if line[saved.marker] == marker =>
      Some((saved.marker, saved.end))
    _ => None
  }
  let (start, end) = scanned_run(line, at, previous, c => c == marker)
  let suffix = {
    indent: start,
    ascii_indent: start,
    marker: start,
    end,
    closes: self.space_end(end) == line.length(),
    tabs: [],
  }
  self.fence = Some(suffix)
  suffix
}

///|
fn Lookahead::fence_indent(
  self : Lookahead,
  opening : String,
  origin : Int32,
  from : Int32,
  child~ : Bool = false,
) -> (Int32, Int32)? {
  let line = self.line
  let run = scanned_run(line, from, self.indentation, @tokenizer.is_space)
  self.indentation = Some(run)
  let marker = run.1
  guard marker >= origin && line.get(marker) == Some(opening[0]) else {
    return None
  }
  let suffix = self.fence_suffix(marker)
  guard suffix.closes && suffix.end - marker >= opening.length() else {
    return None
  }
  // An origin inside the marker run hides all its earlier markers. Its own
  // remaining run can close only when the callback is at that exact origin.
  if marker > suffix.marker {
    return if from == marker && origin == marker {
      Some((marker, 0))
    } else {
      None
    }
  }
  let first = origin.min(from)
  while suffix.indent > first {
    let i = suffix.indent - 1
    let unit = line[i]
    guard @tokenizer.is_space(unit) else { return None }
    if suffix.indent == suffix.ascii_indent && unit is (' ' | '\t') {
      suffix.ascii_indent = i
    }
    if unit == '\t' {
      suffix.tabs.push(i)
    }
    suffix.indent = i
  }
  // A nested mode decides whether it consumes non-ASCII indentation together
  // with the marker, e.g. as one token inside a multiline comment.
  guard !child || from >= suffix.ascii_indent else { return None }
  let tabs = if suffix.tabs.is_empty() {
    0
  } else {
    match suffix.tabs.binary_search_by(i => origin.compare(i)) {
      Ok(i) => i + 1
      Err(i) => i
    }
  }
  Some((marker, marker - origin + tabs * 3))
}

///|
// An unescaped delimiter or a backslash without a following dot-matching
// code unit ends these runs in link labels, titles and angle autolinks.
fn escaped_end(line : StringView, from : Int32, close : UInt16) -> Int32 {
  for i = from; i < line.length(); {
    let c = line[i]
    if c == close {
      break i
    }
    if c == '\\' {
      guard line.get(i + 1) is Some(next) && dot(next) else { break i }
      continue i + 2
    }
    continue i + 1
  } nobreak {
    line.length()
  }
}

///|
fn link_argument(line : StringView, from : Int32) -> Bool {
  let start = if line.get(from) == Some(' ') { from + 1 } else { from }
  let close : UInt16 = match line.get(start) {
    Some('(') if start == from => ')'
    Some('[') => ']'
    _ => return false
  }
  let end = @lexer.take_while_view(line, start + 1, c => c != close && dot(c))
  line.get(end) == Some(close)
}

///|
fn[T] Cursor::image_label(self : Cursor[T], alt : Bool) -> Bool {
  let line = self.string
  let from = slice_index(line, self.pos)
  if !alt && line.get(from) != Some('[') {
    return false
  }
  let start = if alt { from } else { from + 1 }
  guard line.unsafe_view(start~, end=line.length()).find_code_unit(']')
    is Some(n) else {
    return false
  }
  let after = start + n + 1
  if alt {
    return link_argument(line, after)
  }
  let argument = if line.get(after) == Some(' ') { after + 1 } else { after }
  line.get(argument) is Some('(' | '[')
}

///|
fn[T] Cursor::angle_link(self : Cursor[T]) -> String? {
  let line = self.string
  let from = slice_index(line, self.pos)
  let rest = line.unsafe_view(start=from, end=line.length())
  let scheme = if rest.has_prefix("https://") {
    8
  } else if rest.has_prefix("http://") || rest.has_prefix("ftps://") {
    7
  } else if rest.has_prefix("ftp://") {
    6
  } else {
    0
  }
  if scheme > 0 {
    let end = escaped_end(line, from + scheme, '>')
    if end > from + scheme && line.get(end) == Some('>') {
      return Some("linkInline")
    }
  }
  // The first usable @ leaves the longest possible address body.
  guard line.get(from) is Some(c) && !(c is ('>' | ' ' | '\\')) else {
    return None
  }
  let at = @lexer.take_while_view(line, from + 1, c => {
    !(c is ('@' | '>' | ' ' | '\\'))
  })
  guard line.get(at) == Some('@') else { return None }
  let end = escaped_end(line, at + 1, '>')
  if end > at + 1 && line.get(end) == Some('>') {
    Some("linkEmail")
  } else {
    None
  }
}

///|
fn[T] Cursor::footnote_body(self : Cursor[T], definition : Bool) -> Bool {
  let line = self.string
  let from = slice_index(line, self.pos)
  let end = escaped_end(line, from, ']')
  if definition {
    return line.get(end) == Some(']') && line.get(end + 1) == Some(':')
  }
  self.pos += end - from
  end > from
}

///|
fn[T] Cursor::link_title(self : Cursor[T]) -> Unit {
  let line = self.string
  let from = slice_index(line, self.pos)
  let quote = @lexer.take_while_view(line, from, @tokenizer.is_space)
  guard quote > from else { return }
  let marker : UInt16 = match line.get(quote) {
    Some('(') => ')'
    Some(c) if c is ('\u0022' | '\'') => c
    _ => return
  }
  let end = escaped_end(line, quote + 1, marker)
  if end > quote + 1 && line.get(end) == Some(marker) {
    self.pos += end + 1 - from
  }
}

///|
fn[T] Cursor::html_open(self : Cursor[T]) -> Bool {
  guard self.match_re(html_open_re, consume=false) is Some(m) else {
    return false
  }
  let from = slice_index(self.string, self.pos)
  let end = from + m.content().length()
  // The upstream attribute value [^>]+ accepts any nonempty run up to the
  // next > or EOL, even a single space or one surrogate exposed by a host.
  self.string[end - 1] != '=' || (self.string.get(end) is Some(c) && c != '>')
}

///|
fn markdown_attribute(line : StringView, from : Int32, end : Int32) -> Bool {
  for start = from; start < end; {
    guard line.unsafe_view(start~, end~).find("markdown"[:]) is Some(offset) else {
      return false
    }
    let at = start + offset
    if md_attr_re.execute(line.unsafe_view(start=at, end~)) is Some(_) {
      return true
    }
    continue at + "markdown".length()
  }
  false
}
