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
  mut tag_end : (String, Int32, Int32)?
  mut generics : GenericLookahead?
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
priv struct GenericLookahead {
  line : String
  starts : Set[Int32]
  mut from : Int32
  mut tail : Bool
  mut item : Bool
  mut after_close : Bool
  mut spaced_close : Bool
}

///|
// The generic prefix is a nonempty sequence of ordinary code units or
// <...> groups followed by comma, optional whitespace and >. Work backwards:
// tail accepts zero more items, item accepts at least one, and after_close
// resumes at the position following the nearest >.
fn[T] Routing::generic_arrow(
  self : Routing[T],
  line : String,
  pos : Int32,
) -> Bool {
  let cache = match self.generics {
    Some(c) if c.line.length() == line.length() && physical_equal(c.line, line) =>
      c
    _ => {
      let c : GenericLookahead = {
        line,
        starts: Set([]),
        from: line.length(),
        tail: false,
        item: false,
        after_close: false,
        spaced_close: false,
      }
      self.generics = Some(c)
      c
    }
  }
  // A multiplexing host may expose a longer prefix on each call. Only the
  // suffix from this candidate can affect its match. A rewind extends that
  // same reverse scan from its saved state.
  for i = cache.from - 1; i >= pos; i = i - 1 {
    let c = line[i]
    match c {
      '<' => {
        if cache.item {
          cache.starts.insert(i)
        }
        cache.item = cache.after_close
        cache.tail = cache.item
      }
      '>' => {
        cache.after_close = cache.tail
        cache.item = false
        cache.tail = false
      }
      _ => {
        cache.item = cache.tail
        cache.tail = cache.item || (c == ',' && cache.spaced_close)
      }
    }
    if !@tokenizer.is_space(c) {
      cache.spaced_close = c == '>'
    }
  }
  cache.from = cache.from.min(pos)
  cache.starts.contains(pos)
}

///|
fn[T] Routing::closes_tag_at_eol(
  self : Routing[T],
  line : String,
  pos : Int32,
) -> Bool {
  // ^[^>]*>\s*$ holds between the last two '>'s, with only space after
  // the final one. Every expression on this line can share that interval.
  let (_, previous, last) = match self.tag_end {
    Some((cached, _, _) as entry) if physical_equal(cached, line) => entry
    _ => {
      let mut last = line.length() - 1
      while last >= 0 && @tokenizer.is_space(line[last]) {
        last -= 1
      }
      if last < 0 || line[last] != '>' {
        last = -1
      }
      let mut previous = last - 1
      while previous >= 0 && line[previous] != '>' {
        previous -= 1
      }
      let entry = (line, previous, last)
      self.tag_end = Some(entry)
      entry
    }
  }
  previous < pos && pos <= last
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
  allowed : (T) -> Bool,
) -> Step {
  let ch = line.get(pos)
  match frame.section {
    JavaScript(_) => {
      if ch == Some('<') &&
        !self.generic_arrow(line, pos) &&
        allowed(frame.child) {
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
        if !tag || line.get(from) != Some('/') {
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
