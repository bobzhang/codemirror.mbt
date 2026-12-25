///|
priv enum Region {
  Html
  Ruby
  Attribute(UInt16)
}

///|
/// Route raw Haml tokens to an HTML or Ruby child.
struct Routing {
  mut region : Region
  mut indented : Int32
  mut line_start : Bool
  mut previous_style : String?
  mut previous_indent : Int32
}

///|
#alias(new, pending_deprecated="Use `Routing(...)` instead")
pub fn Routing::Routing() -> Routing {
  {
    region: Html,
    indented: 0,
    line_start: false,
    previous_style: None,
    previous_indent: 0,
  }
}

///|
fn slice_start(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn literal(line : String, pos : Int32, s : String) -> Bool {
  let from = slice_start(line, pos)
  from <= line.length() - s.length() &&
  line.unsafe_range_equal(start=from, s, other_start=0, len=s.length())
}

///|
fn attribute_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('-' | '#' | '.')
}

///|
fn Routing::ruby_token(
  self : Routing,
  line : String,
  pos : Int32,
  ruby : (Int32) -> (Int32, String?),
  at_base : () -> Bool,
) -> (Int32, String?) {
  if self.region is Attribute(q) && line.get(pos) == Some(q) && at_base() {
    self.region = Html
    return (pos + 1, Some("closeAttributeTag"))
  }
  if literal(line, pos, "-#") {
    (line.length(), Some("comment"))
  } else {
    ruby(pos)
  }
}

///|
pub fn Routing::read(
  self : Routing,
  line : String,
  pos : Int32,
  sol : Bool,
  indentation : () -> Int32,
  html : (Int32) -> (Int32, String?),
  ruby : (Int32) -> (Int32, String?),
  at_base : () -> Bool,
) -> (Int32, String?) {
  if sol {
    self.indented = indentation()
    self.line_start = true
  }
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let (end, style) = match self.region {
    Ruby | Attribute(_) => self.ruby_token(line, pos, ruby, at_base)
    Html => self.html_token(line, pos, html, ruby, at_base)
  }
  self.line_start = false
  if style is Some(s) && s != "" && s != "commentLine" {
    self.previous_style = style
    self.previous_indent = self.indented
  }
  let end = if self.region is Ruby && end >= line.length() {
    // CodeMirror backs up one unit, peeks, and calls next even if the
    // embedding host has supplied a cursor beyond the buffer.
    let last = end - 1
    if line.get(last) is Some(c) && c != ',' {
      self.region = Html
    }
    if last < line.length() {
      end
    } else {
      last
    }
  } else {
    end
  }
  let style = match style {
    Some("hamlTag") => Some("tag")
    Some("hamlAttribute") => Some("attribute")
    Some("commentLine") => Some("comment")
    Some("closeAttributeTag") => None
    s => s
  }
  (end, style)
}

///|
fn Routing::html_token(
  self : Routing,
  line : String,
  pos : Int32,
  html : (Int32) -> (Int32, String?),
  ruby : (Int32) -> (Int32, String?),
  at_base : () -> Bool,
) -> (Int32, String?) {
  if self.previous_style == Some("comment") &&
    self.indented > self.previous_indent {
    return (line.length(), Some("commentLine"))
  }
  let ch = line.get(pos)
  if self.line_start {
    if ch == Some('!') && literal(line, pos, "!!") {
      return (line.length(), Some("tag"))
    }
    let from = slice_start(line, pos)
    if line.get(from) == Some('%') {
      let words = @lexer.take_while(line, from + 1, c => {
        @lexer.ascii_word(c) || c == ':'
      })
      let tag = @lexer.take_while(line, words, c => {
        @lexer.ascii_word(c) || c is (':' | '#' | '.')
      })
      if tag > from + 1 && line.get(tag) == Some('=') {
        self.region = Ruby
        return (pos + (tag - from) + 1, Some("hamlTag"))
      }
      if words > from + 1 {
        return (pos + (words - from), Some("hamlTag"))
      }
    }
    if ch == Some('/') {
      return (line.length(), Some("comment"))
    }
  }
  if (self.line_start || self.previous_style == Some("hamlTag")) &&
    ch is Some('#' | '.') {
    return (
      @lexer.take_while(line, pos + 1, attribute_unit),
      Some("hamlAttribute"),
    )
  }
  if self.line_start && ch is Some('=' | '-') && !literal(line, pos, "-->") {
    self.region = Ruby
    return self.ruby_token(line, pos, ruby, at_base)
  }
  if self.previous_style
    is Some("hamlTag" | "closeAttributeTag" | "hamlAttribute") {
    if ch == Some('{') && literal(line, pos, "{%") {
      let end = @lexer.take_while(line, pos + 2, c => {
        !(c is ('\r' | '\n' | '\u2028' | '\u2029'))
      })
      return html(end)
    }
    if ch is Some('(' | '{' as c) {
      self.region = Attribute(if c == '(' { ')' } else { '}' })
      return self.ruby_token(line, pos, ruby, at_base)
    }
  }
  html(pos)
}

///|
/// Copy indentation and child routing, clearing the editor’s line-start flag.
pub fn Routing::copy_for_editor(self : Routing) -> Routing {
  { ..self, line_start: false, }
}
