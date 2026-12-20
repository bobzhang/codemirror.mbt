// String searches with JavaScript's semantics (indexOf, lastIndexOf, slice,
// the \s and \w classes), as the upstream finders use them.

///|
/// `s.indexOf(sub, from)`.
fn index_of(s : String, sub : String, from : Int32) -> Int32 {
  let from = from.clamp(min=0, max=s.length())
  let n = sub.length()
  for i = from; i + n <= s.length(); i = i + 1 {
    if matches_at(s, i, sub) {
      return i
    }
  }
  -1
}

///|
/// Whether `sub` is in `s` at `i`.
fn matches_at(s : String, i : Int32, sub : String) -> Bool {
  for j in 0..<sub.length() {
    if s[i + j] != sub[j] {
      return false
    }
  }
  true
}

///|
/// `s.lastIndexOf(sub, from)`.
fn last_index_of(s : String, sub : String, from : Int32) -> Int32 {
  let n = sub.length()
  let mut i = from.min(s.length() - n)
  while i >= 0 {
    if matches_at(s, i, sub) {
      return i
    }
    i -= 1
  }
  -1
}

///|
/// `s.slice(start, end)` (negative offsets count from the end).
fn js_slice(s : String, start : Int32, end : Int32) -> String {
  let len = s.length()
  let norm = (i : Int32) => if i < 0 { (len + i).max(0) } else { i.min(len) }
  let a = norm(start)
  let b = norm(end)
  if b <= a {
    ""
  } else {
    s.unsafe_view(start=a, end=b).to_owned()
  }
}

///|
/// Whether a code unit is in JavaScript's `\s`.
fn is_js_space(c : UInt16) -> Bool {
  let c = c.to_int()
  (c >= 0x09 && c <= 0x0D) ||
  c == 0x20 ||
  c == 0xA0 ||
  c == 0x1680 ||
  (c >= 0x2000 && c <= 0x200A) ||
  c == 0x2028 ||
  c == 0x2029 ||
  c == 0x202F ||
  c == 0x205F ||
  c == 0x3000 ||
  c == 0xFEFF
}

///|
/// The first offset of `s` not in `\s` (`s.search(/\S/)`), or -1.
fn first_non_space(s : String) -> Int32 {
  for i in 0..<s.length() {
    if !is_js_space(s[i]) {
      return i
    }
  }
  -1
}

///|
fn is_js_word(c : UInt16) -> Bool {
  let c = c.to_int()
  (c >= 0x30 && c <= 0x39) ||
  (c >= 0x41 && c <= 0x5A) ||
  (c >= 0x61 && c <= 0x7A) ||
  c == 0x5F
}

///|
/// Whether `word` is in `s` between word boundaries (`/\bword\b/`).
fn has_word(s : String, word : String) -> Bool {
  let n = word.length()
  let mut i = index_of(s, word, 0)
  while i >= 0 {
    let before = i == 0 || !is_js_word(s[i - 1])
    let after = i + n >= s.length() || !is_js_word(s[i + n])
    if before && after {
      return true
    }
    i = index_of(s, word, i + 1)
  }
  false
}

///|
/// The column of the end of `s`'s leading whitespace, with tabs `tab_size`
/// columns apart (upstream's `countColumn(s, null, tabSize)`). A tab size
/// below 1 counts as 1.
fn count_column(s : String, tab_size : Int32) -> Int32 {
  let tab_size = tab_size.max(1)
  let end = match first_non_space(s) {
    -1 => s.length()
    e => e
  }
  let mut n = 0
  for i in 0..<end {
    if s[i] == '\t' {
      n += tab_size - n % tab_size
    } else {
      n += 1
    }
  }
  n
}
