///|
priv struct PendingTag {
  name : String
  // New chunks are prepended so parser copies can share an immutable prefix.
  reversed : @list.List[String]
}

///|
fn PendingTag::attributes(self : PendingTag) -> String {
  self.reversed.rev().iter().join("")
}

///|
/// Accumulate an XML opening tag and select an embedded language.
struct Routing {
  // Exposed by the editor while it gathers an opening tag's attributes.
  mut in_tag : PendingTag?
}

///|
fn name_is(name : String, expected : String) -> Bool {
  guard name.length() == expected.length() else { return false }
  for i in 0..<name.length() {
    if !tag_unit_equal(name[i], expected[i]) {
      return false
    }
  }
  true
}

///|
/// Whether an HTML tag uses a built-in embedded language.
pub fn default_tag(name : String) -> Bool {
  name_is(name, "script") || name_is(name, "style")
}

///|
fn js_line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
fn attr_value(text : String, attr : String) -> String {
  let n = text.length()
  for i = 0; i < n; {
    if !@tokenizer.is_space(text[i]) {
      continue i + 1
    }
    let name = @tokenizer.whitespace_end(text, i)
    if !text.unsafe_view(start=name, end=n).has_prefix(attr) {
      continue name
    }
    let equal = @tokenizer.whitespace_end(text, name + attr.length())
    if text.get(equal) != Some('=') {
      continue name
    }
    let value = @tokenizer.whitespace_end(text, equal + 1)
    let start = if text.get(value) is Some('\'' | '"') {
      value + 1
    } else {
      value
    }
    let mut end = start
    while end < n && !(text[end] is ('\'' | '"')) {
      end += 1
    }
    if end == start {
      // Optional whitespace can supply the capture when a quoted value is
      // empty, just as in the reference attribute expression.
      if value > equal + 1 {
        return ""
      }
      continue name
    }
    let first = @tokenizer.whitespace_end(text, start).min(end)
    while end > first && @tokenizer.is_space(text[end - 1]) {
      end -= 1
    }
    return text.unsafe_view(start=first, end~).to_owned()
  } nobreak {
    ""
  }
}

///|
/// Resolve the default child for the raw attribute fragment from `Routing::observe`.
/// CodeMirror recognizes an attribute only after whitespace in that fragment.
/// In particular, a line break immediately after the tag name adds no whitespace.
pub fn mode_for_tag_fragment(name : String, attrs : String) -> String {
  let script = name_is(name, "script")
  guard script || name_is(name, "style") else { return "text/plain" }
  let lang = attr_value(attrs, "lang").to_lower()
  if script {
    if lang.contains("javascript") || lang.contains("babel") {
      return "javascript"
    }
    match attr_value(attrs, "type").to_lower() {
      ""
      | "module"
      | "text/javascript"
      | "text/x-javascript"
      | "text/ecmascript"
      | "text/x-ecmascript"
      | "application/javascript"
      | "application/x-javascript"
      | "application/ecmascript"
      | "application/x-ecmascript" => "javascript"
      _ => "text/plain"
    }
  } else {
    if lang == "css" {
      return "css"
    }
    match attr_value(attrs, "type").to_lower() {
      ""
      | "stylesheet"
      | "x-stylesheet"
      | "text/stylesheet"
      | "text/x-stylesheet"
      | "css"
      | "x-css"
      | "text/css"
      | "text/x-css" => "css"
      _ => "text/plain"
    }
  }
}

///|
fn style_word(c : UInt16) -> Bool {
  c is ('A'..<='Z' | 'a'..<='z' | '0'..<='9' | '_')
}

///|
fn tag_style(style : String?) -> Bool {
  guard style is Some(s) else { return false }
  for start = 0; start < s.length(); {
    guard s.unsafe_view(start~, end=s.length()).find("tag") is Some(offset) else {
      return false
    }
    let i = start + offset
    let end = i + 3
    if (i == 0 || !style_word(s[i - 1])) &&
      !(s.get(end) is Some(c) && style_word(c)) {
      return true
    }
    continue end
  } nobreak {
    false
  }
}

///|
pub fn[T] Routing::observe(
  self : Routing,
  style : String?,
  current : String,
  tag_name : () -> String?,
  at_eol : Bool,
  known : (String) -> Bool,
  select : (String, String) -> T,
  empty : T,
) -> (String, T)? {
  // All tag styles from XML contain a separate "tag" class. XML obtains
  // its tagName from the full token, including in a closing tag.
  let tag = tag_style(style)
  if tag &&
    !current.is_empty() &&
    !current
    .code_units()
    .iter()
    .any(c => @tokenizer.is_space(c) || c is ('<' | '>' | '/')) &&
    tag_name() is Some(name) &&
    known(name) {
    self.in_tag = Some({ name, reversed: @list.List([]), })
  } else if self.in_tag is Some(it) {
    if tag && current.has_suffix(">") {
      self.in_tag = None
      let name = it.name
      let attrs = it.attributes()
      // The original .* stops at an embedded JS line separator.
      let end = for i in 0..<attrs.length() {
        if js_line_break(attrs[i]) {
          break i
        }
      } nobreak {
        attrs.length()
      }
      let mode = if current == ">" {
        select(name, attrs[:end].to_owned())
      } else {
        empty
      }
      return Some((name, mode))
    }
    let reversed = @list.cons(current, it.reversed)
    self.in_tag = Some({
      ..it,
      reversed: if at_eol {
        @list.cons(" ", reversed)
      } else {
        reversed
      },
    })
  }
  None
}

///|
/// Legacy ECMAScript /i compares UTF-16 units, accepts only single-unit
/// uppercase mappings, and keeps non-ASCII characters distinct from ASCII.
fn canonical_unit(c : UInt16) -> UInt16 {
  if c is (0xD800..<=0xDFFF) {
    return c
  }
  let upper = @case_mapping.full_uppercase(c.to_int().unsafe_to_char())
  if upper.length() == 1 && upper[0] >= 128 {
    upper[0]
  } else {
    c
  }
}

///|
fn tag_unit_equal(c : UInt16, other : UInt16) -> Bool {
  if c == other {
    return true
  }
  if c < 128 || other < 128 {
    return (c is ('A'..<='Z') && c + 32 == other) ||
      (other is ('A'..<='Z') && other + 32 == c)
  }
  canonical_unit(c) == canonical_unit(other)
}

///|
fn closing_at(
  line : String,
  start : Int32,
  limit : Int32,
  name : String,
) -> Bool {
  guard start >= 0 &&
    start <= limit - 2 &&
    line[start] == '<' &&
    line[start + 1] == '/' else {
    return false
  }
  let mut i = start + 2
  while i < limit && @tokenizer.is_space(line[i]) {
    i += 1
  }
  guard name.length() <= limit - i else { return false }
  for j in 0..<name.length() {
    let c = line[i + j]
    if !tag_unit_equal(c, name[j]) {
      return false
    }
  }
  i += name.length()
  while i < limit && @tokenizer.is_space(line[i]) {
    i += 1
  }
  i < limit && line[i] == '>'
}

///|
/// Locate closing tags in the range visible to a child tokenizer.
struct Closing {
  // Offsets into the original line, limited to the current child token.
  at : (String, Int32, Int32) -> Bool
  find : (String, Int32, Int32) -> Int32?
}

///|
pub fn Closing::named(name : String) -> Closing {
  {
    at: (line, start, limit) => closing_at(line, start, limit, name),
    find: (line, start, limit) => {
      for i = start; i < limit; {
        guard line.unsafe_view(start=i, end=limit).find_code_unit('<')
          is Some(offset) else {
          return None
        }
        let pos = i + offset
        if closing_at(line, pos, limit, name) {
          return Some(pos)
        }
        continue pos + 1
      } nobreak {
        None
      }
    },
  }
}

///|
pub fn Closing::clip(
  self : Closing,
  fragment : StringView,
  start : Int32,
  end : Int32,
) -> Int32 {
  let line = fragment.data()
  let right = fragment.start_offset() + fragment.length()
  let token = @lexer.token_view(fragment, start, end)
  let from = token.start_offset()
  let limit = from + token.length()
  if (self.find)(line, from, limit) is Some(close) {
    return end - (limit - close)
  }
  let partial = limit > from &&
    (
      line[limit - 1] == '<' ||
      (limit >= from + 2 && line[limit - 2] == '<' && line[limit - 1] == '/')
    )
  let back = end - (limit - from)
  // After rewinding, StringStream.match(current) restores the cursor only
  // if it can match the same slice. Both slices end at limit, so their
  // starting offsets must agree. An out-of-buffer cursor can change that.
  if partial &&
    (
      @lexer.token_view(fragment, back, back).start_offset() != from ||
      (self.at)(line, from, right)
    ) {
    back
  } else {
    end
  }
}

///|
pub fn closing_indent(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  text.get(i) == Some('<') && text.get(i + 1) == Some('/')
}

///|
#alias(new, pending_deprecated="Use `Routing(...)` instead")
pub fn Routing::Routing() -> Routing {
  { in_tag: None, }
}

///|
pub fn Routing::copy(self : Routing) -> Routing {
  { in_tag: self.in_tag, }
}

///|
/// Return the opening tag and its attributes collected so far.
pub fn Routing::pending_tag(self : Routing) -> String? {
  self.in_tag.map(tag => tag.name + " " + tag.attributes())
}

///|
/// Use host-supplied matching rules for custom tag names.
#alias(new, pending_deprecated="Use `Closing(...)` instead")
pub fn Closing::Closing(
  at~ : (String, Int32, Int32) -> Bool,
  find~ : (String, Int32, Int32) -> Int32?,
) -> Closing {
  { at, find, }
}

///|
/// Match a closing tag within a half-open UTF-16 range.
pub fn Closing::matches(
  self : Closing,
  text : String,
  start : Int32,
  limit : Int32,
) -> Bool {
  start >= 0 &&
  start <= limit &&
  limit <= text.length() &&
  (self.at)(text, start, limit)
}
