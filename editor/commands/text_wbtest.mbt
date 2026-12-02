// On JavaScript, check the portable character classes against upstream's
// expressions, which the JavaScript build uses: every code unit, and
// strings of several code units.

///|
extern "js" fn search_non_space(s : String) -> Int32 =
  #|(s) => s.search(/\S/)

///|
fn unit_string(c : Int32) -> String {
  let b = StringBuilder()
  b.write_char(c.unsafe_to_char())
  b.to_string()
}

///|
extern "js" fn js_has_case(s : String) -> Bool =
  #|(s) => s.toUpperCase() != s.toLowerCase()

///|
test "word, extending and space classes match JavaScript for every code unit" {
  let mut words = 0
  let mut extending = 0
  let mut newer = 0
  for c in 0..<0x10000 {
    let s = unit_string(c)
    let word = word_char_basic(s)
    if word_char_basic_portable(s) != word {
      // Only a code unit that the case-mapping data, on a newer Unicode
      // version than this engine's, gives a case pair (the browser's version
      // decides upstream).
      assert_true(
        !word &&
        !js_has_case(s) &&
        @case_mapping.uppercase(s) != @case_mapping.lowercase(s),
        msg="word \{c}",
      )
      newer += 1
    }
    let ext = extending_char(s)
    assert_eq(extending_char_portable(s), ext, msg="extending \{c}")
    assert_eq(extending_unit_at(s, 0), ext, msg="extending unit \{c}")
    assert_eq(space_char_portable(s), space_char(s), msg="space \{c}")
    if word {
      words += 1
    }
    if ext {
      extending += 1
    }
  }
  // Guard against a vacuous comparison, and against wide disagreement.
  assert_true(words > 40000)
  assert_true(newer < 100, msg="\{newer} newer case pairs")
  assert_true(extending > 900)
}

///|
let samples : Array[String] = [
  "",
  "ab",
  "-é",
  "é-",
  "\u{80}",
  "\u{80}a",
  "a\u{300}",
  "\u{300}a",
  "  x",
  " \u{A0}\u{FEFF}",
  "\t\n",
  "ß",
  "ΣΑ",
  "\u{1F600}",
  "\u{1F600}".unsafe_substring(start=0, end=1),
  "x\u{0301}\u{0302}",
  "日本",
  "-",
  "--é",
]

///|
test "the classes match JavaScript on strings of several code units" {
  for s in samples {
    assert_eq(word_char_basic_portable(s), word_char_basic(s), msg="word \{s}")
    assert_eq(extending_char_portable(s), extending_char(s), msg="ext \{s}")
    assert_eq(space_char_portable(s), space_char(s), msg="space \{s}")
    assert_eq(
      non_space_index_portable(s),
      search_non_space(s),
      msg="non-space \{s}",
    )
    assert_eq(first_non_space(s), search_non_space(s), msg="non-space \{s}")
    for i in -2..<=(s.length() + 2) {
      assert_eq(char_at_portable(s, i), char_at(s, i), msg="charAt \{s} \{i}")
    }
  }
}
