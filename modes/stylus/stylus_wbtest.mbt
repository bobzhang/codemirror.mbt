///|
test "first-word decisions remain valid for shorter and longer Stylus windows" {
  let conf : Conf = { recent: None, indent_unit: 2, override_style: None, }
  for
    text in [
      "name =  value.foo", "  name =    ", "[    name(, foo", ":: name => title",
      "0  name/*(", "aBCdE, + suffix", "A / tail", "abc no more",
    ] {
    let scan = end => {
      let prefix = text.unsafe_view(start=0, end~)
      let words = conf.words(prefix)
      for simple in [true, false] {
        assert_eq(
          words.word(simple~),
          first_word(prefix, simple~),
          msg=text + " at " + end.to_string(),
        )
      }
    }
    for end in 0..<=text.length() {
      scan(end)
    }
    for end = text.length(); end >= 0; end = end - 1 {
      scan(end)
    }
  }
}
