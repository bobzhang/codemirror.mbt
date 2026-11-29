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
priv struct Routing[T] {
  mut frame : Frame[T]
  mut generics : (String, Int32, Int32, Bool)?
  mut tag_end : (String, Int32, Int32, Bool)?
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
// An initial ordinary item or one complete <...> group must precede the comma.
// Spaces after that comma use the ECMAScript whitespace class.
fn generic_ending(text : StringView, needs_item : Bool) -> Bool {
  let first = if needs_item { 1 } else { 0 }
  guard first < text.length() else { return false }
  // Only the final comma before the close could terminate the generic list.
  let body = text.unsafe_view(start=first, end=text.length())
  guard body.rev_find_code_unit(',') is Some(comma) else { return false }
  lexmatch body.unsafe_view(start=comma, end=body.length()) with longest {
    (
      re"^,[\u0009-\u000d \u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]*$",
      after=_,
    ) => true
    _ => false
  }
}

///|
fn[T] Routing::generic_arrow(
  self : Routing[T],
  line : String,
  pos : Int32,
) -> Bool {
  if self.generics is Some((source, first, end, result)) &&
    first <= pos &&
    pos < end &&
    physical_equal(source, line) {
    // JS compares strings by value. Retain the current line so an equal
    // string with different backing is compared only once.
    self.generics = Some((line, first, end, result))
    // Starts with another opener before the next > consume the same group.
    if first == pos {
      return result
    }
    let tail = line.unsafe_view(start=pos + 1, end~)
    lexmatch tail with longest {
      (re"^[^<>]*<", after=_) => return result
      _ => ()
    }
  }
  let (end, result) = for from = pos + 1; from < line.length(); {
    let tail = line.unsafe_view(start=from, end=line.length())
    guard tail.find_code_unit('>') is Some(n) else {
      break (line.length(), false)
    }
    let close = from + n
    let part = line.unsafe_view(start=from, end=close)
    if part.find_code_unit('<') is None {
      if from == pos + 1 {
        return generic_ending(part, true)
      }
      break (close + 1, generic_ending(part, false))
    }
    let next = close + 1
    // Consume short adjacent groups in one regular-expression pass. Bound
    // this view so a long group body still uses the bulk delimiter search.
    let window = line.unsafe_view(
      start=next,
      end=next + (line.length() - next).min(1024),
    )
    guard window.rev_find_code_unit('>') is Some(last) else { continue next }
    let skipped = lexmatch
      window.unsafe_view(start=0, end=last + 1) with longest {
      (re"^(?:[^<>]*<[^>]*>)+" as groups, after=_) => groups.length()
      _ => 0
    }
    continue next + skipped
  } nobreak {
    (line.length(), false)
  }
  self.generics = Some((line, pos, end, result))
  result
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
  if self.tag_end is Some((source, first, end, result)) &&
    first <= pos &&
    pos <= end &&
    physical_equal(source, line) {
    self.tag_end = Some((line, first, end, result))
    return result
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
