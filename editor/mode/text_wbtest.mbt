// On JavaScript, check the portable string operations against the host's
// String methods and regexps, which the JavaScript build uses.

///|
/// The high and low halves of U+1F600.
let hi : String = "\u{1F600}".unsafe_substring(start=0, end=1)

///|
let lo : String = "\u{1F600}".unsafe_substring(start=1, end=2)

///|
let samples : Array[String] = [
  "",
  "a",
  "abc",
  "abcabc",
  "\t  x\ty",
  " \u{A0}\u{FEFF}x",
  "\u{85}\u{180E}\u{200B}",
  "a\u{1F600}b",
  "\u{1F600}",
  hi,
  "x" + lo + "y",
  "İi\u{307}",
  "ΑΣ ΟΣΑ σς",
  "ÄÖÜß",
  "\u{10400}\u{10428}",
  "line\r\nnext\u{2028}",
  "ǅǄǆ",
  "ΐΰ",
]

///|
test "charAt, indexOf and slice match JavaScript at every offset" {
  let needles = ["", "a", "bc", hi, lo, "\u{1F600}", "x", "zz"]
  for s in samples {
    for i in -3..<=(s.length() + 3) {
      assert_eq(char_at_portable(s, i), @js.str_char_at(s, i), msg="\{s} \{i}")
      for n in needles {
        assert_eq(
          index_of_portable(s, n, i),
          @js.str_index_of(s, n, i),
          msg="\{s} \{n} \{i}",
        )
      }
      for j in -3..<=(s.length() + 3) {
        assert_eq(slice_portable(s, i, j), @js.str_slice(s, i, j))
      }
    }
  }
}

///|
test "space_at and first_non_space match JavaScript's \\s" {
  for c in 0..<0x10000 {
    let s = String::from_array([c.unsafe_to_char()])
    assert_eq(space_at_portable(s, 0), space_at(s, 0), msg="\{c}")
  }
  for s in samples {
    for i in -2..<=(s.length() + 2) {
      assert_eq(space_at_portable(s, i), space_at(s, i))
    }
    assert_eq(@tokenizer.whitespace_end(s, 0), first_non_space(s))
  }
}

///|
test "lowercasing matches JavaScript for every code point" {
  let differ = []
  for c in 0..<0x110000 {
    if c >= 0xD800 && c < 0xE000 {
      continue
    }
    let s = String::from_array([c.unsafe_to_char()])
    if lower_portable(s) != @js.to_lower(s) {
      differ.push(c)
    }
  }
  // Characters assigned after the JavaScript engine's Unicode version (Node
  // 25 has Unicode 17, the portable tables 18): it leaves them unchanged,
  // while the portable tables lowercase them. Node 25 differs on 20.
  assert_true(differ.length() < 100)
  let unknown = differ.filter(c => {
    let s = String::from_array([c.unsafe_to_char()])
    @js.to_lower(s) == s
  })
  assert_eq(unknown.length(), differ.length())
  for s in samples {
    assert_eq(lower_portable(s), @js.to_lower(s), msg=s)
  }
  for
    s in [
      "ΑΣ", "ΑΣ.", "ΑΣΑ", "Σ", " Σ ", "ΑΣ\u{301}", "Α\u{301}Σ", "AΣ'",
      "ΑΣ\u{1F600}",
    ] {
    assert_eq(lower_portable(s), @js.to_lower(s), msg=s)
  }
  assert_eq(lower_portable(hi), hi)
  assert_eq(lower_portable(lo + "A" + hi), lo + "a" + hi)
}

///|
test "the +xml and +json MIME checks match the regexps" {
  let names = [
    "image/svg+xml", "application/ld+json", "a_1-b/c_2-d+xml", "application/vnd.api+json",
    "image/svg+XML", "image/svg+xml\n", "\nimage/svg+xml", "/svg+xml", "image/+xml",
    "a/b/c+xml", "é/svg+xml", "image/svg+xmlx", "+xml", "a/+json", "a/b+json+xml",
    "a b/c+xml", "a/b+xml+xml", "a/b", "", "/", "a/b+jsonx", "A/B+json",
  ]
  for n in names {
    assert_eq(is_suffix_mime_portable(n, "+xml"), is_xml_mime(n), msg=n)
    assert_eq(is_suffix_mime_portable(n, "+json"), is_json_mime(n), msg=n)
  }
}
