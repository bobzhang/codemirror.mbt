// Portable versions of the token-type regexps in highlight_text_js.mbt.
// Native and Wasm-GC use them; on JavaScript only highlight_text_wbtest.mbt
// does, to check them against the regexps.

///|
/// `/(?:^|\s+)line-(background-)?(\S+)/.exec(ty)`: the start and end of the
/// match, whether `background-` matched, and the class name.
#warnings("-unused_value")
fn next_line_class_portable(ty : String) -> (Int32, Int32, Bool, String)? {
  let n = ty.length()
  let prefix = "line-"
  let bg = "background-"
  let is_space = (i : Int32) => @tokenizer.is_space(ty.code_unit_at(i))
  // The end of the non-space run starting at `i`.
  let word_end = (i : Int32) => {
    let mut j = i
    while j < n && !is_space(j) {
      j += 1
    }
    j
  }
  // A match whose `line-` starts at `at`, if a class name follows it.
  let try_at = (at : Int32) => {
    guard at + prefix.length() <= n &&
      js_slice(ty, at, at + prefix.length()) == prefix else {
      return None
    }
    let after = at + prefix.length()
    if after + bg.length() <= n &&
      js_slice(ty, after, after + bg.length()) == bg {
      let name = after + bg.length()
      let end = word_end(name)
      if end > name {
        return Some((end, true, js_slice(ty, name, end)))
      }
    }
    // Without `background-` (also when nothing follows it): `\S+` takes the
    // rest of the word.
    let end = word_end(after)
    if end > after {
      Some((end, false, js_slice(ty, after, end)))
    } else {
      None
    }
  }
  if try_at(0) is Some((end, is_bg, cls)) {
    return Some((0, end, is_bg, cls))
  }
  // `\s+line-`: since `line-` cannot start inside whitespace, a match starting
  // at a whitespace run has its `line-` at the run's end. Test each run once.
  let mut p = 0
  while p < n {
    if !is_space(p) {
      p += 1
      continue
    }
    let mut q = p
    while q < n && is_space(q) {
      q += 1
    }
    if try_at(q) is Some((end, is_bg, cls)) {
      return Some((p, end, is_bg, cls))
    }
    p = q
  }
  None
}

///|
/// `ty.replace(/( |^)overlay .*/, "")`: drop the first ` overlay ` (or a
/// leading `overlay `) and the rest of the line after it.
#warnings("-unused_value")
fn strip_overlay_suffix_portable(ty : String) -> String {
  let n = ty.length()
  let key = "overlay "
  let line_end = (from : Int32) => {
    let mut j = from
    while j < n {
      let c = ty.code_unit_at(j)
      if c == '\n' || c == '\r' || c == 0x2028 || c == 0x2029 {
        break
      }
      j += 1
    }
    j
  }
  for p in 0..<n {
    if p == 0 && js_slice(ty, 0, key.length()) == key {
      let end = line_end(key.length())
      return js_slice(ty, end, n)
    }
    if ty.code_unit_at(p) == ' ' &&
      js_slice(ty, p + 1, p + 1 + key.length()) == key {
      let end = line_end(p + 1 + key.length())
      return js_slice(ty, 0, p) + js_slice(ty, end, n)
    }
  }
  ty
}
