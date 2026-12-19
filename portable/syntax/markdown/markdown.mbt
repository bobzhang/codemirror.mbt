///|
/// Markdown as a `Mode[State]` with one line of lookahead.
///
/// Two features need more than one line. A fenced code block embeds the
/// language named by its info string: the outer state holds that language's
/// `TokenizerState`, so the block highlights as the language would on its
/// own. An underlined (setext) heading is known only from the line below
/// it, which the mode reads through the declared lookahead.
///
/// `gfm` adds GitHub's strikethrough, task list boxes and bare URLs.
/// `resolve` maps a fence's language name to a tokenizer.
pub fn mode(
  gfm~ : Bool = false,
  resolve~ : (String) -> @syntax.Tokenizer? = _ => None,
) -> @syntax.Mode[State] {
  let languages = Languages::{ resolve, names: Map([]), tokenizers: [], }
  @syntax.Mode::new(
    if gfm {
      "gfm"
    } else {
      "markdown"
    },
    initial=State::{
      block: Flow,
      list_indent: 0,
      paragraph: false,
      underline: false,
      inline: plain_inline,
    },
    lookahead=1,
    tokenize_line=(line, state, sink) => {
      Line::{ text: line, sink, gfm, languages, }.tokenize(state)
    },
  )
}

///|
/// The state between two lines.
#derive(Eq, Hash, Debug)
struct State {
  block : Block
  /// The content column of the open list item, or 0 outside lists.
  list_indent : Int32
  /// The line before was paragraph text, which a later line may continue.
  paragraph : Bool
  /// This line underlines the heading above it.
  underline : Bool
  /// Emphasis left open at the end of the paragraph's previous line.
  inline : Inline
}

///|
#derive(Eq, Hash, Debug)
priv enum Block {
  Flow
  /// Inside a fenced code block.
  Fence(
    marker~ : UInt16,
    length~ : Int32,
    indent~ : Int32,
    language~ : Int32,
    inner~ : @syntax.TokenizerState?,
  )
}

///|
/// Emphasis open at a position: the delimiter character that opened each
/// kind, or 0.
#derive(Eq, Hash, Debug)
priv struct Inline {
  em : UInt16
  strong : UInt16
  strike : Bool
}

///|
let plain_inline : Inline = { em: 0, strong: 0, strike: false, }

///|
/// Fence languages resolved so far. Resolution is memoized here, in the
/// mode, so a state only stores the small index.
priv struct Languages {
  resolve : (String) -> @syntax.Tokenizer?
  names : Map[String, Int32]
  tokenizers : Array[@syntax.Tokenizer]
}

///|
/// The index of the tokenizer for `name`, or -1 when nothing resolves it.
/// Aliases of one language share an index, so their states compare equal:
/// two tokenizers with the same name are the same language.
/// Names that resolve to nothing are not remembered: a half-typed name
/// would otherwise stay in the table for good.
fn Languages::index(self : Languages, name : String) -> Int32 {
  if self.names.get(name) is Some(index) {
    return index
  }
  guard (self.resolve)(name) is Some(tokenizer) else { return -1 }
  let index = match
    self.tokenizers.search_by(known => known.name == tokenizer.name) {
    Some(index) => index
    None => {
      self.tokenizers.push(tokenizer)
      self.tokenizers.length() - 1
    }
  }
  self.names[name] = index
  index
}

///|
let heading : @syntax.Tag = @syntax.Tag::new(Heading)

///|
let code : @syntax.Tag = @syntax.Tag::new(String)

///|
let url : @syntax.Tag = @syntax.Tag::new(String)

///|
let meta : @syntax.Tag = @syntax.Tag::new(Meta)

///|
let punctuation : @syntax.Tag = @syntax.Tag::new(Punctuation)

///|
let quote : @syntax.Tag = @syntax.Tag::new(Quote)

///|
let link : @syntax.Tag = @syntax.Tag::new(Link)

///|
let escape : @syntax.Tag = @syntax.Tag::new(Escape)

///|
let emphasis : @syntax.Tag = @syntax.Tag::new(Emphasis)

///|
let strong : @syntax.Tag = @syntax.Tag::new(Strong)

///|
let deleted : @syntax.Tag = @syntax.Tag::new(Deleted)

///|
let html_tag : @syntax.Tag = @syntax.Tag::new(Tag)

///|
priv struct Line {
  text : StringView
  sink : @syntax.TokenSink
  gfm : Bool
  languages : Languages
}

///|
fn is_space(c : UInt16) -> Bool {
  c == ' ' || c == '\t'
}

///|
fn is_blank(text : StringView) -> Bool {
  for c in text.code_units() {
    if !is_space(c) {
      return false
    }
  }
  true
}

///|
/// The end of `text` without trailing spaces and tabs.
fn trimmed_end(text : StringView) -> Int32 {
  let mut end = text.length()
  while end > 0 && is_space(text[end - 1]) {
    end -= 1
  }
  end
}

///|
/// The length of the run of `c` starting at `from`.
fn run(text : StringView, from : Int32, c : UInt16) -> Int32 {
  let mut end = from
  while end < text.length() && text[end] == c {
    end += 1
  }
  end - from
}

///|
/// A setext underline: up to three columns of indentation, then `=` or `-`
/// only, then trailing spaces.
fn is_underline(text : StringView) -> Bool {
  let (column, start) = @syntax.leading_whitespace(text)
  guard column <= 3 && start < text.length() else { return false }
  let c = text[start]
  guard c == '=' || c == '-' else { return false }
  start + run(text, start, c) == trimmed_end(text)
}

///|
/// A thematic break at `start`: three or more `*`, `-` or `_`, possibly
/// spaced out, and nothing else.
fn is_rule(text : StringView, start : Int32) -> Bool {
  let c = text[start]
  guard c is ('*' | '-' | '_') else { return false }
  let mut count = 0
  for i in start..<text.length() {
    let d = text[i]
    if d == c {
      count += 1
    } else if !is_space(d) {
      return false
    }
  }
  count >= 3
}

///|
/// The end of a list marker at `start` and its spacing, or `None`.
fn list_marker(text : StringView, start : Int32) -> (Int32, Int32)? {
  let n = text.length()
  let marker_end = match text[start] {
    '-' | '+' | '*' => start + 1
    '0'..<='9' => {
      let mut end = start
      while end < n && end - start < 9 && text[end] is ('0'..<='9') {
        end += 1
      }
      guard end < n && text[end] is ('.' | ')') else { return None }
      end + 1
    }
    _ => return None
  }
  guard marker_end == n || is_space(text[marker_end]) else { return None }
  let mut content = marker_end
  while content < n && content - marker_end < 4 && is_space(text[content]) {
    content += 1
  }
  Some((marker_end, content))
}

///|
fn Line::tokenize(self : Line, state : State) -> State {
  let text = self.text
  if state.block is Fence(marker~, length~, indent~, language~, inner~) {
    return self.fence_line(state, marker, length, indent, language, inner)
  }
  if is_blank(text) {
    return {
      ..state,
      paragraph: false,
      underline: false,
      inline: plain_inline,
    }
  }
  if state.underline {
    self.sink.push(0, trimmed_end(text), heading)
    return {
      ..state,
      paragraph: false,
      underline: false,
      inline: plain_inline,
    }
  }
  let (column, start) = @syntax.leading_whitespace(text)
  // A line indented less than the open list item is outside it. After
  // something other than paragraph text that closes the list; after
  // paragraph text only a block other than a lazy paragraph line does.
  let outside = state.list_indent > 0 && column < state.list_indent
  let list_indent = if outside && !state.paragraph {
    0
  } else {
    state.list_indent
  }
  let relative = if list_indent > 0 && column >= list_indent {
    column - list_indent
  } else {
    column
  }
  let flow = { ..state, list_indent, underline: false, inline: plain_inline, }
  let block = {
    ..flow,
    list_indent: if outside {
      0
    } else {
      list_indent
    },
    paragraph: false,
  }
  if relative >= 4 && !state.paragraph {
    self.sink.push(start, text.length(), code)
    return block
  }
  let c = text[start]
  if relative <= 3 {
    if c == '#' {
      let level = run(text, start, '#')
      let after = start + level
      if level <= 6 && (after == text.length() || is_space(text[after])) {
        let end = trimmed_end(text)
        self.sink.push(start, after, heading)
        ignore(self.inline(after, end, Some(heading), plain_inline))
        return block
      }
    }
    if c == '`' || c == '~' {
      let length = run(text, start, c)
      let info = text[start + length:]
      if length >= 3 && !(c == '`' && info.contains_char('`')) {
        self.sink.push(start, trimmed_end(text), meta)
        let language = self.fence_language(info)
        let inner = if language >= 0 {
          Some(self.languages.tokenizers[language].initial)
        } else {
          None
        }
        return {
          ..block,
          block: Fence(marker=c, length~, indent=column, language~, inner~),
        }
      }
    }
    if is_rule(text, start) {
      self.sink.push(start, trimmed_end(text), punctuation)
      return { ..block, list_indent: 0, }
    }
    if c == '>' {
      self.sink.push(start, start + 1, quote)
      let inline = self.inline(
        start + 1,
        text.length(),
        Some(quote),
        plain_inline,
      )
      ignore(inline)
      return block
    }
    if list_marker(text, start) is Some((marker_end, content)) {
      self.sink.push(start, marker_end, punctuation)
      let mut from = content
      if self.gfm &&
        text[content:] is ['[', ' ' | 'x' | 'X', ']', ..] &&
        (content + 3 == text.length() || is_space(text[content + 3])) {
        self.sink.push(content, content + 3, meta)
        from = content + 3
      }
      let content_column = if content == text.length() {
        column + (marker_end - start) + 1
      } else {
        @syntax.leading_whitespace(text[:content]).0 + content - start
      }
      let inline = self.inline(from, text.length(), None, plain_inline)
      return { ..flow, list_indent: content_column, paragraph: true, inline, }
    }
    if !state.paragraph && c == '[' && self.reference_definition(start) {
      return block
    }
  }
  // Paragraph text. Outside lists, the next line may turn it into a heading.
  let underlined = list_indent == 0 &&
    self.sink.lookahead() >= 1 &&
    self.sink.next_line(1) is Some(next) &&
    is_underline(next)
  if underlined {
    ignore(self.inline(start, trimmed_end(text), Some(heading), plain_inline))
    return { ..block, underline: true, }
  }
  let inline = self.inline(start, text.length(), None, state.inline)
  { ..flow, paragraph: true, inline, }
}

///|
/// The tokenizer index for a fence's info string: its first word,
/// lowercased.
fn Line::fence_language(self : Line, info : StringView) -> Int32 {
  let (_, start) = @syntax.leading_whitespace(info)
  let mut end = start
  while end < info.length() &&
        !is_space(info[end]) &&
        !(info[end] is ('{' | ',')) {
    end += 1
  }
  guard end > start else { return -1 }
  self.languages.index(info[start:end].to_lower().to_owned())
}

///|
/// Where the closing fence on `text` starts and how long it is, or `None`
/// when `text` does not close a fence of `size` or more `marker`s. A closing
/// fence may be indented up to three columns past the content column of the
/// list it is in, wherever the opening fence was.
fn closes_fence(
  text : StringView,
  list_indent : Int32,
  marker : UInt16,
  length : Int32,
) -> (Int32, Int32)? {
  let (column, start) = @syntax.leading_whitespace(text)
  let relative = if list_indent > 0 && column >= list_indent {
    column - list_indent
  } else {
    column
  }
  guard relative <= 3 && start < text.length() && text[start] == marker else {
    return None
  }
  let size = run(text, start, marker)
  if size >= length && start + size == trimmed_end(text) {
    Some((start, size))
  } else {
    None
  }
}

///|
/// How many leading spaces a content line loses: up to the opening fence's
/// indentation.
fn fence_strip(text : StringView, indent : Int32) -> Int32 {
  let mut strip = 0
  while strip < indent && strip < text.length() && text[strip] == ' ' {
    strip += 1
  }
  strip
}

///|
fn Line::fence_line(
  self : Line,
  state : State,
  marker : UInt16,
  length : Int32,
  indent : Int32,
  language : Int32,
  inner : @syntax.TokenizerState?,
) -> State {
  let text = self.text
  if closes_fence(text, state.list_indent, marker, length)
    is Some((start, size)) {
    self.sink.push(start, start + size, meta)
    return { ..state, block: Flow, paragraph: false, }
  }
  let strip = fence_strip(text, indent)
  guard inner is Some(inner) else {
    self.sink.push(strip, text.length(), code)
    return state
  }
  let tokenizer = self.languages.tokenizers[language]
  // The fenced language reads ahead as it would see the lines: without the
  // fence's indentation, and only up to the closing fence.
  let list_indent = state.list_indent
  let next = self.sink.embed(strip, tokenizer, text[strip:], inner, following=line => {
    if closes_fence(line, list_indent, marker, length) is Some(_) {
      None
    } else {
      Some(line[fence_strip(line, indent):])
    }
  })
  if next == inner {
    state
  } else {
    {
      ..state,
      block: Fence(marker~, length~, indent~, language~, inner=Some(next)),
    }
  }
}

///|
/// `[label]: destination "title"`.
fn Line::reference_definition(self : Line, start : Int32) -> Bool {
  let text = self.text
  guard text[start:].find("]:") is Some(close) && close > 1 else {
    return false
  }
  let colon = start + close + 2
  self.sink.push(start, colon, link)
  let (_, rest) = @syntax.leading_whitespace(text[colon:])
  self.sink.push(colon + rest, trimmed_end(text), url)
  true
}

///|
fn is_punctuation(c : UInt16) -> Bool {
  c is ('!'..<='/' | ':'..<='@' | '['..<='`' | '{'..<='~')
}

///|
fn is_whitespace(c : UInt16) -> Bool {
  c is (' ' | '\t' | 0xa0)
}

///|
/// The style of ordinary text under the open emphasis.
fn style(inline : Inline, plain : @syntax.Tag?) -> @syntax.Tag? {
  if inline.strong != 0 {
    Some(strong)
  } else if inline.em != 0 {
    Some(emphasis)
  } else if inline.strike {
    Some(deleted)
  } else {
    plain
  }
}

///|
/// The end of the bracketed text that opens at `open`, or `None`.
fn closing(text : StringView, open : Int32, close : UInt16) -> Int32? {
  let opener = text[open]
  let mut depth = 0
  let mut i = open
  while i < text.length() {
    let c = text[i]
    if c == '\\' {
      i += 2
      continue
    }
    if c == opener && opener != close {
      depth += 1
    } else if c == close {
      depth -= 1
      if depth == 0 || opener == close {
        return Some(i + 1)
      }
    }
    i += 1
  }
  None
}

///|
/// The end of a bare URL at `start` (GFM), or `None`.
fn bare_url(text : StringView, start : Int32) -> Int32? {
  let rest = text[start:]
  guard rest.has_prefix("http://") ||
    rest.has_prefix("https://") ||
    rest.has_prefix("www.") else {
    return None
  }
  guard start == 0 ||
    !(text[start - 1] is ('a'..<='z' | 'A'..<='Z' | '0'..<='9')) else {
    return None
  }
  let mut end = start
  while end < text.length() && !is_whitespace(text[end]) && text[end] != '<' {
    end += 1
  }
  while end > start &&
        text[end - 1]
        is ('.' | ',' | ':' | ';' | '"' | '\'' | ')' | '*' | '_' | '~') {
    end -= 1
  }
  if end > start + 4 {
    Some(end)
  } else {
    None
  }
}

///|
/// Tokenize inline Markdown over `from..to`. Ordinary text takes the style
/// of the open emphasis, else `plain` (`None` leaves a gap). Returns the
/// emphasis still open at `to`.
fn Line::inline(
  self : Line,
  from : Int32,
  to : Int32,
  plain : @syntax.Tag?,
  open : Inline,
) -> Inline {
  let text = self.text
  let sink = self.sink
  let mut inline = open
  let mut i = from
  fn text_run(start : Int32, end : Int32) {
    if style(inline, plain) is Some(tag) {
      sink.push(start, end, tag)
    }
  }

  while i < to {
    let c = text[i]
    match c {
      '\\' if i + 1 < to && is_punctuation(text[i + 1]) => {
        sink.push(i, i + 2, escape)
        i += 2
      }
      '`' => {
        let n = run(text, i, '`')
        let mut j = i + n
        let mut end = None
        while j < to {
          if text[j] == '`' {
            let m = run(text, j, '`')
            if m == n {
              end = Some(j + m)
              break
            }
            j += m
          } else {
            j += 1
          }
        }
        match end {
          Some(end) => {
            sink.push(i, end, code)
            i = end
          }
          None => {
            text_run(i, i + n)
            i += n
          }
        }
      }
      '!' | '[' => {
        let open = if c == '!' { i + 1 } else { i }
        let target = if open < to && text[open] == '[' {
          closing(text[:to], open, ']')
        } else {
          None
        }
        match target {
          Some(label_end) if label_end < to && text[label_end] is ('(' | '[') => {
            let close : UInt16 = if text[label_end] == '(' { ')' } else { ']' }
            match closing(text[:to], label_end, close) {
              Some(end) => {
                sink.push(i, label_end, link)
                sink.push(label_end, end, if close == ')' { url } else { link })
                i = end
              }
              None => {
                text_run(i, open + 1)
                i = open + 1
              }
            }
          }
          _ => {
            text_run(i, i + 1)
            i += 1
          }
        }
      }
      '<' =>
        match closing(text[:to], i, '>') {
          Some(end) if end - i > 2 => {
            let body = text[i + 1:end - 1]
            if body.contains(":") || body.contains("@") {
              sink.push(i, end, link)
              i = end
            } else if body[0] is ('a'..<='z' | 'A'..<='Z' | '/' | '!') {
              sink.push(i, end, html_tag)
              i = end
            } else {
              text_run(i, i + 1)
              i += 1
            }
          }
          _ => {
            text_run(i, i + 1)
            i += 1
          }
        }
      '*' | '_' => {
        let n = run(text, i, c)
        let end = i + n
        let before : UInt16 = if i > 0 { text[i - 1] } else { ' ' }
        let after : UInt16 = if end < to { text[end] } else { ' ' }
        let left = !is_whitespace(after) &&
          (
            !is_punctuation(after) ||
            is_whitespace(before) ||
            is_punctuation(before)
          )
        let right = !is_whitespace(before) &&
          (
            !is_punctuation(before) ||
            is_whitespace(after) ||
            is_punctuation(after)
          )
        let (can_open, can_close) = if c == '_' {
          (
            left && (!right || is_punctuation(before)),
            right && (!left || is_punctuation(after)),
          )
        } else {
          (left, right)
        }
        let mut rest = n
        let mut at = i
        // Close first: the inner emphasis, then the outer one.
        if can_close {
          if rest >= 2 && inline.strong == c {
            sink.push(at, at + 2, strong)
            inline = { ..inline, strong: 0, }
            at += 2
            rest -= 2
          }
          if rest >= 1 && inline.em == c {
            sink.push(
              at,
              at + 1,
              if inline.strong != 0 {
                strong
              } else {
                emphasis
              },
            )
            inline = { ..inline, em: 0, }
            at += 1
            rest -= 1
          }
        }
        if can_open && rest > 0 {
          if rest >= 2 && inline.strong == 0 {
            inline = { ..inline, strong: c, }
            sink.push(at, at + 2, strong)
            at += 2
            rest -= 2
          }
          if rest >= 1 && inline.em == 0 {
            inline = { ..inline, em: c, }
            sink.push(at, at + 1, style(inline, plain).unwrap())
            at += 1
            rest -= 1
          }
        }
        text_run(at, end)
        i = end
      }
      '~' if self.gfm && i + 1 < to && text[i + 1] == '~' => {
        if inline.strike {
          sink.push(i, i + 2, style(inline, plain).unwrap())
          inline = { ..inline, strike: false, }
        } else {
          inline = { ..inline, strike: true, }
          sink.push(i, i + 2, style(inline, plain).unwrap())
        }
        i += 2
      }
      'h' | 'w' if self.gfm && bare_url(text[:to], i) is Some(end) => {
        sink.push(i, end, link)
        i = end
      }
      _ => {
        // Ordinary text up to the next character that may start syntax.
        let mut end = i + 1
        while end < to &&
              !(text[end]
              is ('\\' | '`' | '!' | '[' | '<' | '*' | '_' | '~' | 'h' | 'w')) {
          end += 1
        }
        text_run(i, end)
        i = end
      }
    }
  }
  inline
}
