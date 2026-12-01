// Behaviour of the string stream's character and string operations. The
// expected values come from the JavaScript backend (String.prototype.charAt,
// indexOf, slice and toLowerCase, and the `\s` character class); the other
// backends must produce the same results.

///|
fn stream(s : String, pos~ : Int32 = 0) -> @mode.StringStream {
  let st = @mode.StringStream::new(s)
  st.pos = pos
  st
}

///|
test "peek and next read one UTF-16 code unit, including surrogate halves" {
  let st = stream("a\u{1F600}b")
  let seen = []
  while st.next() is Some(c) {
    seen.push(c.length())
  }
  debug_inspect(seen, content="[1, 1, 1, 1]")
  let st = stream("\u{1F600}", pos=1)
  assert_eq(st.peek().map(c => c.code_unit_at(0).to_int()), Some(0xde00))
  assert_eq(st.peek_str(), "\u{1F600}".unsafe_substring(start=1, end=2))
  st.pos = 2
  assert_eq(st.peek(), None)
  assert_eq(st.peek_str(), "")
  st.pos = -1
  assert_eq(st.peek_str(), "")
  assert_eq(st.eat("x"), None)
  assert_eq(st.pos, -1)
}

///|
test "eat, eat_any and eat_while compare single code units" {
  let st = stream("aab\u{1F600}")
  assert_eq(st.eat_while("a"), true)
  assert_eq(st.pos, 2)
  assert_eq(st.eat_any("xyzb"), Some("b"))
  assert_eq(st.eat_any("\u{1F600}").map(c => c.length()), Some(1))
  assert_eq(st.pos, 4)
  assert_eq(st.eat_any("\u{1F600}").map(c => c.length()), Some(1))
  assert_eq(st.eol(), true)
  assert_eq(st.eat_any("abc"), None)
  let st = stream("abc")
  assert_eq(st.eat_any(""), None)
  assert_eq(st.eat(""), None)
  assert_eq(st.eat_fn(c => c == "a"), Some("a"))
  assert_eq(st.eat_while_fn(c => c != "c"), true)
  assert_eq(st.pos, 2)
}

///|
test "eat_space uses the JavaScript whitespace class" {
  let spaces = [
    " ", "\t", "\n", "\r", "\u{0B}", "\u{0C}", "\u{A0}", "\u{1680}", "\u{2000}",
    "\u{200A}", "\u{2028}", "\u{2029}", "\u{202F}", "\u{205F}", "\u{3000}", "\u{FEFF}",
  ]
  for s in spaces {
    let st = stream(s + "x")
    assert_eq(st.eat_space(), true, msg="space \{s.code_unit_at(0)}")
    assert_eq(st.pos, 1)
  }
  for s in ["\u{85}", "\u{180E}", "\u{200B}", "x"] {
    let st = stream(s)
    assert_eq(st.eat_space(), false, msg="not space \{s.code_unit_at(0)}")
    assert_eq(st.pos, 0)
  }
  let st = stream("  ", pos=-1)
  assert_eq(st.eat_space(), false)
  assert_eq(st.pos, -1)
  let st = stream("  ", pos=5)
  assert_eq(st.eat_space(), false)
  assert_eq(st.pos, 5)
}

///|
test "skip_to follows indexOf, including empty needles and odd cursors" {
  let st = stream("abcabc", pos=1)
  assert_eq(st.skip_to("a"), true)
  assert_eq(st.pos, 3)
  assert_eq(st.skip_to("z"), false)
  assert_eq(st.pos, 3)
  assert_eq(st.skip_to(""), true)
  assert_eq(st.pos, 3)
  st.pos = 9
  assert_eq(st.skip_to(""), true)
  assert_eq(st.pos, 6)
  st.pos = -4
  assert_eq(st.skip_to("b"), true)
  assert_eq(st.pos, 1)
  st.pos = -4
  assert_eq(st.skip_to(""), true)
  assert_eq(st.pos, 0)
  let st = stream("x\u{1F600}y")
  assert_eq(st.skip_to("\u{1F600}".unsafe_substring(start=1, end=2)), true)
  assert_eq(st.pos, 2)
}

///|
test "current and match_str slice by code units" {
  let st = stream("a\u{1F600}b")
  st.start = 1
  st.pos = 2
  assert_eq(st.current().code_unit_at(0).to_int(), 0xd83d)
  assert_eq(st.current().length(), 1)
  st.start = 3
  st.pos = 1
  // Like slice, not substring: the bounds are not swapped.
  assert_eq(st.current(), "")
  st.start = -2
  st.pos = 2
  assert_eq(st.current(), "")
  let st = stream("hello")
  assert_eq(st.match_str("hel", consume=false), true)
  assert_eq(st.pos, 0)
  assert_eq(st.match_str("help"), false)
  assert_eq(st.match_str("hello world"), false)
  assert_eq(st.match_str(""), true)
  assert_eq(st.match_str("hello"), true)
  assert_eq(st.pos, 5)
  assert_eq(st.match_str(""), true)
  let st = stream("ab", pos=-1)
  assert_eq(st.match_str("ab"), false)
}

///|
test "case-insensitive match_str lowercases with full Unicode mapping" {
  let st = stream("HeLLo")
  assert_eq(st.match_str("hello", case_insensitive=true), true)
  assert_eq(st.pos, 5)
  // "İ" lowercases to "i̇": the pattern is one unit long, so only one
  // unit of the line is compared and the match fails.
  let st = stream("i\u{307}x")
  assert_eq(st.match_str("\u{130}", case_insensitive=true), false)
  // The other way round, the line's one unit lowercases to two.
  let st = stream("\u{130}x")
  assert_eq(st.match_str("i\u{307}", case_insensitive=true), false)
  let st = stream("\u{130}x")
  assert_eq(st.match_str("\u{130}", case_insensitive=true), true)
  assert_eq(st.pos, 1)
  let st = stream("ÄÖÜ ΣΑΣ")
  assert_eq(st.match_str("äöü σας", case_insensitive=true), true)
  assert_eq(st.pos, 7)
  let st = stream("ΑΣ")
  assert_eq(st.match_str("ας", case_insensitive=true), true)
  let st = stream("ΑΣ")
  assert_eq(st.match_str("ασ", case_insensitive=true), false)
  let st = stream("\u{10400}")
  assert_eq(st.match_str("\u{10428}", case_insensitive=true), true)
  assert_eq(st.pos, 2)
  // U+10400 and U+10428 share their high surrogate, and a lone surrogate
  // lowercases to itself.
  let st = stream("\u{10400}")
  assert_eq(
    st.match_str(
      "\u{10428}".unsafe_substring(start=0, end=1),
      case_insensitive=true,
    ),
    true,
  )
  assert_eq(st.pos, 1)
}

///|
test "column and indentation count tabs" {
  let st = @mode.StringStream::new("\t  x\ty", tab_size=4)
  assert_eq(st.indentation(), 6)
  st.start = 5
  assert_eq(st.column(), 8)
  st.line_start = 1
  assert_eq(st.column(), 4)
  assert_eq(st.indentation(), 2)
  let st = @mode.StringStream::new("\u{A0}\u{FEFF}\u{3000}x", tab_size=4)
  assert_eq(st.indentation(), 3)
  let st = @mode.StringStream::new("\u{85}x", tab_size=4)
  assert_eq(st.indentation(), 0)
  let st = @mode.StringStream::new("   ", tab_size=4)
  assert_eq(st.indentation(), 3)
}
