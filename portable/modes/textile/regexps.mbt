///|
priv enum Pattern {
  DefinitionEnd
  BlockLayout
  ListLayout
  DrawTable
  LinkDef
  Definition
  HtmlLine
  BlockName
  TextChunk
  Attrs
  ListMark
  LinkHead
  HeadingCell
  CellAttrs
  TableChunk
  FootCite
  Special
  InlineHtml
  Url
  SpaceEnd
  Nonspace
}

///|
fn literal(line : StringView, at : Int32, text : String) -> Bool {
  at >= 0 &&
  at <= line.length() &&
  line.unsafe_view(start=at, end=line.length()).has_prefix(text[:])
}

///|
fn seek(line : StringView, at : Int32, c : UInt16) -> Int32 {
  if at >= line.length() {
    return line.length()
  }
  at +
  line
  .unsafe_view(start=at, end=line.length())
  .find_code_unit(c)
  .unwrap_or(line.length() - at)
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn js_break(c : UInt16) -> Bool {
  c is ('\r' | '\n' | '\u2028' | '\u2029')
}

///|
fn name_end(line : StringView, at : Int32) -> Int32 {
  if literal(line, at, "fn") {
    let digits = @lexer.take_while_view(line, at + 2, digit)
    if digits > at + 2 {
      return digits
    }
  }
  if line.get(at) == Some('h') && line.get(at + 1) is Some('1'..<='6') {
    return at + 2
  }
  for word in ["div", "bc", "bq", "notextile", "pre", "table", "p"] {
    if literal(line, at, word) {
      return at + word.length()
    }
  }
  at
}

///|
// Padding matches one or two greedy runs. The last '(' in a run can instead
// begin a selector if a layout or cell suffix requires backtracking.
fn padding_end(
  line : StringView,
  at : Int32,
  alternatives : (Array[Int32], Set[Int32])?,
) -> Int32 {
  let mut end = at
  for _ in 0..<2 {
    guard line.get(end) is Some('(' | ')' as ch) else { break }
    end = @lexer.take_while_view(line, end + 1, c => c == ch)
    if ch == '(' && end - 1 > at && alternatives is Some((pending, _)) {
      pending.push(end - 1)
    }
  }
  end
}

///|
fn attrs_end(
  line : StringView,
  at : Int32,
  cell~ : Bool = false,
  alternatives~ : (Array[Int32], Set[Int32])? = None,
) -> Int32 {
  let mut i = at
  while i < line.length() {
    if alternatives is Some((_, seen)) {
      if seen.contains(i) {
        return i
      }
      seen.insert(i)
    }
    match line[i] {
      '/' | '\\' if cell && line.get(i + 1) is Some('0'..<='9') =>
        i = @lexer.take_while_view(line, i + 2, digit)
      '<' | '>' | '=' => i += 1
      '(' => {
        if i + 2 < line.length() && line[i + 1] != '(' && line[i + 2] != ')' {
          let close = seek(line, i + 3, ')')
          if close < line.length() {
            if alternatives is Some((pending, _)) {
              pending.push(padding_end(line, i, alternatives))
            }
            i = close + 1
            continue
          }
        }
        i = padding_end(line, i, alternatives)
      }
      ')' => i = padding_end(line, i, alternatives)
      '{' => {
        let end = seek(line, i + 1, '}')
        if end == i + 1 || end == line.length() {
          break
        }
        i = end + 1
      }
      '[' => {
        let end = @lexer.take_while_view(line, i + 1, c => !(c is ('[' | ']')))
        if end == i + 1 || line.get(end) != Some(']') {
          break
        }
        i = end + 1
      }
      _ => break
    }
  }
  i
}

///|
/// Padding parentheses and parenthesized attributes share an opener. For a
/// layout or table cell, try the alternate split only if the suffix is missing.
fn attrs_before(
  line : StringView,
  at : Int32,
  cell~ : Bool = false,
  suffix : (Int32) -> Int32?,
) -> Int32? {
  let pending = [at]
  let seen : Set[Int32] = Set([])
  while pending.pop() is Some(start) {
    let end = attrs_end(line, start, cell~, alternatives=Some((pending, seen)))
    if suffix(end) is Some(match_end) {
      return Some(match_end)
    }
  }
  None
}

///|
fn list_end(line : StringView, at : Int32) -> Int32 {
  if line.get(at) is Some('#' | '*' as c) {
    @lexer.take_while_view(line, at + 1, d => d == c)
  } else {
    at
  }
}

///|
/// In the Textile HTML-line expression each optional text body closes the
/// first captured tag name, even in a later element. The capture may end
/// before the first opening name does, with its suffix consumed as attributes.
fn html_line(line : StringView, at : Int32) -> Bool {
  let mut i = @lexer.take_while_view(line, at, @tokenizer.is_space)
  let mut first : StringView? = None
  let mut captured : StringView? = None
  while i < line.length() {
    if line[i] != '<' {
      return false
    }
    let name = i + (if line.get(i + 1) == Some('/') { 2 } else { 1 })
    let end = @lexer.take_while_view(line, name, @lexer.ascii_word)
    if end == name {
      return false
    }
    if first is None {
      first = Some(line.unsafe_view(start=name, end~))
    }
    let gt = seek(line, end, '>')
    if gt == line.length() {
      return false
    }
    i = gt + 1
    if i == line.length() {
      return true
    }
    let space = @lexer.take_while_view(line, i, @tokenizer.is_space)
    if line.get(space) == Some('<') {
      i = space
      continue
    }
    let lt = seek(line, space, '<')
    if !literal(line, lt, "</") {
      return false
    }
    let k = @lexer.take_while_view(line, lt + 2, @lexer.ascii_word)
    if k == lt + 2 || line.get(k) != Some('>') {
      return false
    }
    let close = line.unsafe_view(start=lt + 2, end=k)
    if captured is Some(w) {
      if w != close {
        return false
      }
    } else {
      guard first is Some(w) && w.has_prefix(close) else { return false }
      captured = Some(close)
    }
    i = k + 1
    if i == line.length() {
      return true
    }
    i = @lexer.take_while_view(line, i, @tokenizer.is_space)
  }
  false
}

///|
fn inline_html(line : StringView, at : Int32) -> Int32? {
  let word = @lexer.take_while_view(line, at, @lexer.ascii_word)
  if word == at {
    return None
  }
  let gt = seek(line, word, '>')
  if gt == line.length() {
    return None
  }
  let lt = seek(line, gt + 1, '<')
  if lt == gt + 1 || !literal(line, lt, "</") {
    return None
  }
  let close = @lexer.take_while_view(line, lt + 2, @lexer.ascii_word)
  let len = close - lt - 2
  if len <= 0 ||
    len > word - at ||
    at + len >= gt ||
    line.get(close) != Some('>') {
    return None
  }
  if line.unsafe_view(start=at, end=at + len) ==
    line.unsafe_view(start=lt + 2, end=close) {
    Some(close + 1)
  } else {
    None
  }
}

///|
fn text_char(c : UInt16, table~ : Bool) -> Bool {
  match c {
    '"' | '_' | '*' | '[' | '(' | '?' | '+' | '~' | '^' | '%' | '@' | '-' =>
      false
    '!' | '=' | '<' => table
    '|' => !table
    _ => true
  }
}

///|
fn matched(line : StringView, at : Int32, p : Pattern) -> Int32? {
  let n = line.length()
  let positive = end => if end > at { Some(end) } else { None }
  match p {
    DefinitionEnd => {
      let mut end = n
      while end > at && @tokenizer.is_space(line[end - 1]) {
        end -= 1
      }
      if end - at < 2 || !literal(line, end - 2, "=:") {
        return None
      }
      if @lexer.take_while_view(line, at, c => !js_break(c)) >= end {
        Some(n)
      } else {
        None
      }
    }
    BlockName => positive(name_end(line, at))
    BlockLayout | ListLayout => {
      let is_block = p is BlockLayout
      let name = if is_block { name_end(line, at) } else { list_end(line, at) }
      if name == at {
        return None
      }
      attrs_before(line, name, end => {
        let mut stop = end
        if is_block {
          if line.get(stop) != Some('.') {
            return None
          }
          stop += 1
          if line.get(stop) == Some('.') {
            stop += 1
          }
          if stop == n {
            return Some(n)
          }
        }
        let space = @lexer.take_while_view(line, stop, @tokenizer.is_space)
        if space > stop {
          Some(space)
        } else {
          None
        }
      })
    }
    DrawTable =>
      if line.get(at) == Some('|') &&
        n - at >= 2 &&
        line[n - 1] == '|' &&
        @lexer.take_while_view(line, at, c => !js_break(c)) == n {
        Some(n)
      } else {
        None
      }
    LinkDef => {
      if line.get(at) != Some('[') {
        return None
      }
      let end = @lexer.take_while_view(line, at + 1, c => {
        !@tokenizer.is_space(c) && c != ']'
      })
      if end == at + 1 || line.get(end) != Some(']') || end + 1 == n {
        return None
      }
      if @lexer.take_while_view(line, end + 1, c => !@tokenizer.is_space(c)) ==
        n {
        Some(n)
      } else {
        None
      }
    }
    Definition => {
      if !literal(line, at, "- ") {
        return None
      }
      for i in (at + 2)..<n {
        if js_break(line[i]) {
          break
        }
        if literal(line, i, ":=") {
          return Some(@lexer.take_while_view(line, i + 2, c => c == '='))
        }
      }
      None
    }
    HtmlLine => if html_line(line, at) { Some(n) } else { None }
    TextChunk =>
      positive(@lexer.take_while_view(line, at, c => text_char(c, table=false)))
    TableChunk =>
      positive(@lexer.take_while_view(line, at, c => text_char(c, table=true)))
    Attrs => positive(attrs_end(line, at))
    ListMark => positive(list_end(line, at))
    LinkHead => {
      let end = seek(line, at, '"')
      if end > at &&
        literal(line, end, "\":") &&
        line.get(end + 2) is Some(c) &&
        !@tokenizer.is_space(c) {
        Some(end + 3)
      } else {
        None
      }
    }
    HeadingCell => if literal(line, at, "|_.") { Some(at + 3) } else { None }
    CellAttrs =>
      attrs_before(line, at, cell=true, end => {
        if end > at && line.get(end) == Some('.') {
          Some(end + 1)
        } else {
          None
        }
      })
    FootCite => {
      let end = @lexer.take_while_view(line, at, digit)
      if end > at && line.get(end) == Some(']') {
        Some(end + 1)
      } else {
        None
      }
    }
    Special => {
      for text in ["r)", "tm)", "c)"] {
        if literal(line, at, text) {
          return Some(at + text.length())
        }
      }
      None
    }
    InlineHtml => inline_html(line, at)
    Url =>
      if line.get(at) == Some(':') &&
        line.get(at + 1) is Some(c) &&
        !@tokenizer.is_space(c) {
        Some(@lexer.take_while_view(line, at + 2, c => !@tokenizer.is_space(c)))
      } else {
        None
      }
    SpaceEnd =>
      if @lexer.take_while_view(line, at, @tokenizer.is_space) == n {
        Some(n)
      } else {
        None
      }
    Nonspace =>
      positive(@lexer.take_while_view(line, at, c => !@tokenizer.is_space(c)))
  }
}

///|
priv struct Cursor {
  line : StringView
  mut pos : Int32
}

///|
fn Cursor::offset(self : Cursor) -> Int32 {
  if self.pos < 0 {
    (self.line.length() + self.pos).max(0)
  } else {
    self.pos.min(self.line.length())
  }
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  let ch = self.line.get(self.pos)
  if self.pos < self.line.length() {
    self.pos += 1
  }
  ch
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::matches(self : Cursor, p : Pattern, consume~ : Bool = true) -> Bool {
  let at = self.offset()
  if matched(self.line, at, p) is Some(end) {
    if consume {
      self.pos += end - at
    }
    true
  } else {
    false
  }
}

///|
fn Cursor::take(self : Cursor, p : Pattern) -> String? {
  let at = self.offset()
  if matched(self.line, at, p) is Some(end) {
    self.pos += end - at
    Some(self.line.unsafe_view(start=at, end~).to_owned())
  } else {
    None
  }
}

///|
priv struct PhraseSearch {
  line : StringView
  // All query offsets in the inclusive range have the same result.
  ranges : Map[String, (Int32, Int32, Bool)]
  mut right_paren : (Int32, Int32)?
}

///|
fn State::has_close(
  self : State,
  line : StringView,
  at : Int32,
  close : String,
) -> Bool {
  let search = match self.phrase_search {
    Some(cached) if cached.line.start_offset() == line.start_offset() &&
      cached.line.length() == line.length() &&
      physical_equal(cached.line.data(), line.data()) => cached
    _ => {
      let fresh : PhraseSearch = { line, ranges: Map([]), right_paren: None, }
      self.phrase_search = Some(fresh)
      fresh
    }
  }
  if search.ranges.get(close) is Some((first, last, found)) &&
    first <= at &&
    at <= last {
    return found
  }
  let mut i = at
  while i < line.length() && !js_break(line[i]) {
    if i > at && !@tokenizer.is_space(line[i - 1]) {
      let mut end = i
      if close == "!" && line[i] == '(' {
        // Nested '(' before this ')' share the same image title end.
        let right_paren = match search.right_paren {
          Some((from, to)) if from <= i + 1 && i + 1 <= to => to
          _ => {
            let to = seek(line, i + 1, ')')
            search.right_paren = Some((i + 1, to))
            to
          }
        }
        if right_paren > i + 1 && right_paren < line.length() {
          end = right_paren + 1
        }
      }
      if line.get(end) == Some(close[0]) &&
        (close.length() == 1 || line.get(end + 1) == Some(close[1])) &&
        !(line.get(end + close.length()) is Some(c) && @lexer.ascii_word(c)) {
        search.ranges[close] = (at, i - 1, true)
        return true
      }
    }
    i += 1
  }
  search.ranges[close] = (at, i, false)
  false
}
