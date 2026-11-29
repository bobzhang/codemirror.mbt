///|
fn at(s : @gfm.State, line : String, pos : Int32) -> String? {
  for span in s.tokenize_line(line) {
    if span.start <= pos && pos < span.end {
      return span.style
    }
  }
  None
}

///|
test "GitHub references preserve Markdown's style and respect code and options" {
  let s = @gfm.State::new()
  assert_true(at(s, "**ref #42**", 6).unwrap().contains("strong link"))
  assert_true(at(s, "repo/project@abcdef0abcd", 0).unwrap().contains("link"))
  assert_eq(at(s, "abcdefa", 0), None)
  assert_eq(
    at(
      @gfm.State::new(options={ "gitHubSpice": Json::boolean(false) }),
      "#42",
      0,
    ),
    None,
  )
  ignore(s.tokenize_line("```"))
  assert_false(at(s, " #42", 1).unwrap_or("").contains("link"))
  ignore(s.tokenize_line("```"))
  assert_true(at(s, "#42", 1).unwrap().contains("link"))
}

///|
test "URL autolinks preserve balanced parentheses and terminal punctuation" {
  let s = @gfm.State::new()
  for
    text in [
      "https://a.test/a_(b)", "WWW123.Example/a", "z39.50r:abc", "a.test/😀",
    ] {
    let row = s.tokenize_line(text + "!")
    for token in row {
      if token.start < text.length() {
        assert_true(token.style.unwrap_or("").contains("link"))
      } else {
        assert_false(token.style.unwrap_or("").contains("link"))
      }
    }
  }
  assert_false(at(s, "sKype:abc", 0).unwrap_or("").contains("link"))
}

///|
test "GFM passes the physical next line to SETEXT and fences to Markdown" {
  let rows = @gfm.tokenize("A title\n=======\n\n~~gone~~ :smile:")
  assert_true(rows[0][0].style.unwrap().contains("header"))
  assert_true(
    rows
    .last()
    .unwrap()
    .iter()
    .any(t => t.style.unwrap_or("").contains("strikethrough")),
  )
}

///|
test "unknown long schemes stay plain and long hostnames can still link" {
  let s = @gfm.State::new()
  let word = "A".repeat(4096)
  let plain = s.tokenize_line(word + ":abc")
  assert_true(plain.iter().all(t => !t.style.unwrap_or("").contains("link")))
  let host = s.tokenize_line(word + ".example.org/path")
  assert_true(host.iter().all(t => t.style.unwrap_or("").contains("link")))
}

///|
test "a raw fenced child can rewind without replaying GFM issue lookahead" {
  let mut rewound = false
  let s = @gfm.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::from_reader(line => {
        (_, pos) => {
          if pos == 1 && !rewound {
            rewound = true
            (0, None)
          } else {
            ((pos + 1).min(line.text.length()), Some("s"))
          }
        }
      }),
    )
  })
  ignore(s.tokenize_line("~~~demo"))
  let result = s.tokenize_line(" #42")
  assert_true(rewound)
  assert_true(
    result.filter(t => t.start >= 1).every(t => t.style == Some("s link")),
  )
}
