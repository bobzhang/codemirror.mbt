///|
test "WordSet answers for views into a longer line" {
  let words = @syntax.WordSet::new(["if", "else", "elif"])
  let line = "  elif x else"
  assert_true(words.contains(line[2:6]))
  assert_true(words.contains(line[9:13]))
  // A prefix, a longer word and a different case are not members.
  assert_false(words.contains(line[2:4]))
  assert_false(words.contains("elifs"))
  assert_false(words.contains("If"))
  assert_false(words.contains(""))
}

///|
test "WordMap gives a word in two groups the first group's value" {
  let words = @syntax.WordMap::new([(["a", "b"], 1), (["b", "c"], 2)])
  debug_inspect(words.get("a"), content="Some(1)")
  debug_inspect(words.get("b"), content="Some(1)")
  debug_inspect(words.get("xcx"[1:2]), content="Some(2)")
  debug_inspect(words.get("d"), content="None")
}

///|
test "WordSet tells apart words that share their ends and middle" {
  // Same length and first, middle and last code units: the same hash.
  let words = @syntax.WordSet::new(["axcxa", "aycya", "azcza", "a", "", "ab"])
  for word in ["axcxa", "aycya", "azcza", "a", "", "ab"] {
    assert_true(words.contains(word))
  }
  for word in ["awcwa", "axcya", "aa", "b", "abc", "axcxaa"] {
    assert_false(words.contains(word))
  }
  assert_false(@syntax.WordSet::new(["a"]).contains(""))
}

///|
test "WordSet handles code units past ASCII and long words" {
  let long = "a".repeat(40)
  let words = @syntax.WordSet::new(["λ", "λx", long])
  assert_true(words.contains("λ"))
  assert_true(words.contains("xλx"[1:3]))
  assert_true(words.contains(long))
  assert_false(words.contains("a".repeat(41)))
  assert_false(words.contains("μ"))
}
