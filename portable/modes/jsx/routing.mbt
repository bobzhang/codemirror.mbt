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
/// Route host-provided JavaScript and XML child states.
struct Routing[T] {
  mut frame : Frame[T]
  mut generics : (String, Int32, Int32, Bool)?
  mut tag_end : (String, Int32, Int32, Bool)?
  // Entering a child also advances the parent's parser over its embedded value.
  enter_xml : (T, Bool) -> T
  skip_expression : (T) -> Unit
  enter_js : (Frame[T], () -> Bool) -> T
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
    pos < end {
    if physical_equal(source, line) {
      // On JS an equal string may have different backing. Remember this row.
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
    } else {
      // A simple tag may return before computing a new group. Drop the old row.
      self.generics = None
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
  let pos = slice_index(line, pos)
  if self.tag_end is Some((source, first, end, result)) &&
    first <= pos &&
    pos <= end &&
    physical_equal(source, line) {
    self.tag_end = Some((line, first, end, result))
    return result
  }
  let tail = line.unsafe_view(start=pos, end=line.length())
  let end = tail.find_code_unit('>').map(n => pos + n).unwrap_or(line.length())
  let closes = end < line.length() &&
    @tokenizer.whitespace_end(line, end + 1) == line.length()
  self.tag_end = Some((line, pos, end, closes))
  closes
}

///|
pub fn expression_indent(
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
  ends_tag~ : () -> Bool,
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
          let child = (self.enter_js)(frame, ends_tag)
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
      let from = slice_index(line, cursor)
      let text = line.unsafe_view(start=from, end=line.length())
      if text.find("*/") is Some(close) {
        let before = text.unsafe_view(start=0, end=close)
        if before.find_code_unit('\r') is None &&
          before.find_code_unit('\n') is None &&
          before.find_code_unit('\u2028') is None &&
          before.find_code_unit('\u2029') is None {
          frame.section = Tag
          return Comment(cursor + close + 2)
        }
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
// XML text can consume an opening expression brace in its last token.
fn[T] Routing::backup_after(
  self : Routing[T],
  frame : Frame[T],
  style : String?,
  current_token : () -> StringView,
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
    Xml | Tag | TagComment =>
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
          return current.length() - stop
        }
      }
    _ => ()
  }
  0
}

///|
#alias(new, pending_deprecated="Use `Routing(...)` instead")
pub fn[T] Routing::Routing(
  root : T,
  enter_xml~ : (T, Bool) -> T,
  skip_expression~ : (T) -> Unit,
  enter_js~ : (T, T?, () -> Bool, () -> Bool) -> T,
  xml_open~ : (T) -> Bool,
) -> Routing[T] {
  {
    frame: { child: root, section: JavaScript(None), prev: None, },
    generics: None,
    tag_end: None,
    enter_xml,
    skip_expression,
    xml_open,
    enter_js: (f, ends_tag) => {
      enter_js(
        f.child,
        f.prev.map(p => p.child),
        () => f.section is Tag,
        ends_tag,
      )
    },
  }
}

///|
pub fn[T] Routing::copy(self : Routing[T], clone : (T) -> T) -> Routing[T] {
  fn copy_frame(frame : Frame[T]) -> Frame[T] {
    {
      child: clone(frame.child),
      section: frame.section,
      prev: frame.prev.map(copy_frame),
    }
  }
  { ..self, frame: copy_frame(self.frame), }
}

///|
pub fn[T] Routing::child(self : Routing[T]) -> T {
  self.frame.child
}

///|
pub fn[T] Routing::in_javascript(self : Routing[T]) -> Bool {
  self.frame.section is JavaScript(_)
}

///|
/// Apply one raw transition with the original host cursor and child token.
pub fn[T] Routing::read(
  self : Routing[T],
  input : () -> (String, Int32),
  allows_tag : (T, () -> Bool) -> Bool,
  current : () -> StringView,
  delegate : (T) -> String?,
) -> (Int32, String?) {
  let frame = self.frame
  let (text, pos) = input()
  match
    self.before(frame, text, pos, allows_tag, ends_tag=() => {
      let (text, pos) = input()
      self.closes_tag_at_eol(text, pos)
    }) {
    Switch => (input().1, None)
    Comment(end) => (end, Some("comment"))
    Delegate => {
      let style = delegate(frame.child)
      let back = self.backup_after(frame, style, current)
      (input().1 - back, style)
    }
  }
}
