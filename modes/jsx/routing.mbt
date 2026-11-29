///|
priv enum Section {
  JavaScript(Int32?) // An absent brace depth identifies the outer program.
  Xml
  Tag
  TagComment
}

///|
priv struct Frame[T] {
  child : T
  mut section : Section
  prev : Frame[T]?
}

///|
priv struct GenericRegion {
  line : String
  from : Int32
  end : Int32
  grouped : Bool
  last_openers : Map[Int32, Bool]
}

///|
priv struct Routing[T] {
  mut frame : Frame[T]
  mut tag_end : (String, Int32, Int32, Bool)?
  mut generics : GenericRegion?
  // Entering a child also advances the parent's parser over its embedded value.
  enter_xml : (T, Bool) -> T
  skip_expression : (T) -> Unit
  enter_js : (T, T?, Bool, () -> Bool) -> T
  xml_open : (T) -> Bool
}

///|
priv enum Step {
  Delegate
  Switch
  Comment(Int32)
}

///|
// A generic list ends in a comma followed only by optional whitespace and >.
fn generic_comma(line : String, from : Int32, close : Int32) -> Int32? {
  guard close > from else { return None }
  let last = line[close - 1]
  if last == ',' {
    return Some(close - 1)
  }
  guard @tokenizer.is_space(last) &&
    line.unsafe_view(start=from, end=close).rev_find_code_unit(',') is Some(i) else {
    return None
  }
  let comma = from + i
  if @lexer.take_while(line, comma + 1, @tokenizer.is_space) == close {
    Some(comma)
  } else {
    None
  }
}

///|
fn[T] Routing::generic_arrow(
  self : Routing[T],
  line : String,
  pos : Int32,
) -> Bool {
  if self.generics is Some(region) &&
    region.from <= pos &&
    pos < region.end &&
    physical_equal(region.line, line) {
    return region.last_openers.get(pos).unwrap_or(region.grouped)
  }
  // Within each <...> group, the last < can start a separate generic only
  // if there is at least one ordinary code unit before that group's comma.
  // Every earlier < consumes a whole group, so all those candidates have
  // the same answer at the first ungrouped >.
  let last_openers : Map[Int32, Bool] = Map([])
  let (end, grouped) = for start = pos + 1; start < line.length(); {
    let suffix = line.unsafe_view(start~, end=line.length())
    guard suffix.find_code_unit('>') is Some(distance) else {
      break (line.length(), false)
    }
    let close = start + distance
    let part = line.unsafe_view(start~, end=close)
    let comma = generic_comma(line, start, close)
    match part.rev_find_code_unit('<') {
      Some(i) => {
        let opener = start + i
        last_openers[opener] = comma is Some(c) && c > opener + 1
        continue close + 1
      }
      None => {
        if start == pos + 1 {
          last_openers[pos] = comma is Some(c) && c > pos + 1
        }
        break (close + 1, comma is Some(_))
      }
    }
  } nobreak {
    (line.length(), false)
  }
  self.generics = Some({ line, from: pos, end, grouped, last_openers, })
  last_openers.get(pos).unwrap_or(grouped)
}

///|
fn[T] Routing::closes_tag_at_eol(
  self : Routing[T],
  line : String,
  pos : Int32,
) -> Bool {
  // Every starting position up to the first > has the same answer. Stop
  // as soon as the next nonspace disproves an end-of-line tag, including
  // when another JSX script follows this one on the same physical line.
  if self.tag_end is Some((cached, first, end, closes)) &&
    first <= pos &&
    pos <= end &&
    cached.length() == line.length() &&
    physical_equal(cached, line) {
    return closes
  }
  let mut end = pos
  while end < line.length() && line[end] != '>' {
    end += 1
  }
  let mut after = end + 1
  while after < line.length() && @tokenizer.is_space(line[after]) {
    after += 1
  }
  let closes = end < line.length() && after == line.length()
  self.tag_end = Some((line, pos, end, closes))
  closes
}

///|
fn expression_indent(
  flat : Int32,
  unit : Int32,
  in_tag : Bool,
  ends_tag : () -> Bool,
  in_element : Bool,
  starts_line : () -> Bool,
  parent_indent : () -> Int32?,
) -> Int32 {
  if in_element && ends_tag() {
    if starts_line() {
      flat - unit
    } else {
      parent_indent().unwrap_or(flat)
    }
  } else if in_tag {
    flat + unit
  } else {
    flat
  }
}

///|
// StringStream.match uses JavaScript slice indices in embedded buffers.
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn[T] Routing::before(
  self : Routing[T],
  frame : Frame[T],
  line : String,
  pos : Int32,
  allows_tag : (T, () -> Bool) -> Bool,
) -> Step {
  let ch = line.get(pos)
  match frame.section {
    JavaScript(_) => {
      if ch == Some('<') &&
        allows_tag(frame.child, () => !self.generic_arrow(line, pos)) {
        self.frame = {
          child: (self.enter_xml)(frame.child, false),
          section: Xml,
          prev: Some(self.frame),
        }
        (self.skip_expression)(frame.child)
        return Switch
      }
      Delegate
    }
    Xml | Tag | TagComment => {
      let tag = frame.section is Tag
      if !(frame.section is TagComment) {
        if ch == Some('{') {
          let child = (self.enter_js)(
            frame.child,
            frame.prev.map(p => p.child),
            tag,
            () => self.closes_tag_at_eol(line, pos),
          )
          self.frame = {
            child,
            section: JavaScript(Some(0)),
            prev: Some(self.frame),
          }
          return Switch
        }
        if tag && ch == Some('<') {
          self.frame = {
            child: (self.enter_xml)(frame.child, true),
            section: Xml,
            prev: Some(self.frame),
          }
          return Switch
        }
        let from = slice_index(line, pos)
        if !tag ||
          line.get(from) != Some('/') ||
          slice_index(line, pos + 2) - from != 2 {
          return Delegate
        }
        match line.get(from + 1) {
          Some('/') => return Comment(line.length())
          Some('*') => frame.section = TagComment
          _ => return Delegate
        }
      }
      let cursor = if tag { pos + 2 } else { pos }
      let mut i = slice_index(line, cursor)
      let from = i
      while i < line.length() &&
            !(line[i] is ('\r' | '\n' | '\u2028' | '\u2029')) {
        if line[i] == '*' && line.get(i + 1) == Some('/') {
          frame.section = Tag
          return Comment(cursor + (i - from) + 2)
        }
        i += 1
      }
      Comment(line.length())
    }
  }
}

///|
fn style_has_tag(style : String) -> Bool {
  let units = style[:]
  let mut i = 0
  while i + 3 <= units.length() {
    if units[i] == 't' &&
      units[i + 1] == 'a' &&
      units[i + 2] == 'g' &&
      (i == 0 || !@lexer.ascii_word(units[i - 1])) &&
      (i + 3 == units.length() || !@lexer.ascii_word(units[i + 3])) {
      return true
    }
    i += 1
  }
  false
}

///|
fn[T] Routing::after(
  self : Routing[T],
  frame : Frame[T],
  style : String?,
  current_token : () -> StringView,
  end : Int32,
) -> Int32 {
  match frame.section {
    JavaScript(Some(depth)) if style is (None | Some("")) => {
      let current = current_token()
      if current == "{" {
        frame.section = JavaScript(Some(depth + 1))
      }
      if current == "}" {
        frame.section = JavaScript(Some(depth - 1))
        if depth == 1 && self.frame.prev is Some(p) {
          self.frame = p
        }
      }
    }
    Xml | Tag =>
      if style is Some(s) && style_has_tag(s) {
        let current = current_token()
        if current.has_suffix(">") {
          if (self.xml_open)(frame.child) {
            frame.section = Xml
          } else if self.frame.prev is Some(p) {
            self.frame = p
          }
        } else if current.has_prefix("<") {
          frame.section = Tag
        }
      } else if style is (None | Some("")) {
        let current = current_token()
        if current.find_code_unit('{') is Some(stop) {
          return end - (current.length() - stop)
        }
      }
    _ => ()
  }
  end
}
