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

///|
test "a clipped GFM overlay uses the same visible physical prefix as Markdown" {
  fn token(line : String, from : Int32, end : Int32) -> (Int32, String?) {
    let source = @tokenizer.Line::new(line).segment(from, end)
    @gfm.State::new().raw_line_reader(source)(0, 0)
  }
  assert_eq(token("ahttps://e.co/p", 1, 15), (5, None))
  assert_eq(token("](https://e.co/p", 2, 16), (5, None))
  let url = "😀https://e.co/p"
  assert_eq(token(url, 2, url.length()), (5, Some("link")))
  for
    (line, from, end, origin) in [
      ("ahttps://e.co/p", 1, 12, 0),
      ("\tx𠮷https://e.co/p", 4, 14, 1),
      ("#42 and https://e.co/p", 2, 18, 2),
      ("**a** https://e.co/p", 4, 15, 0),
    ] {
    let full = @gfm.State::new().raw_line_reader(
      @tokenizer.Line::new(line[:end].to_owned(), start=origin),
    )
    let clipped = @gfm.State::new().raw_line_reader(
      @tokenizer.Line::new(line, start=origin).segment(from, end),
    )
    // A host can retain a token start and retry, or rewind into the prefix.
    for (start, pos) in [(0, 0), (0, 1), (-1, -1), (1, 1), (0, 2)] {
      let (next, style) = full(from + start, from + pos)
      assert_eq(clipped(start, pos), (next - from, style))
    }
  }
}

///|
test "retained GFM readers keep failed hostname runs with their own fragment" {
  let text = " " + "a".repeat(48) + ".org/path"
  let line = @tokenizer.Line::new(text).segment(1, text.length())
  let s = @gfm.State::new()
  let clipped = s.raw_line_reader(line)
  let other = s.raw_line_reader(@tokenizer.Line::new("z".repeat(160)))
  ignore(other(0, 0))
  let (end, style) = clipped(0, 0)
  let expected = @gfm.State::new().raw_line_reader(line)(0, 0)
  assert_eq((end, style), expected)
  assert_eq(style, Some("link"))
}

///|
test "a nested reader preserves the active token and a switched stream starts fresh" {
  let mut visit : ((Int32, Int32) -> (Int32, String?))? = None
  let state = @gfm.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::from_reader(line => {
        (_, pos) => {
          if pos == 1 && visit is Some(other) {
            visit = None
            ignore(other(0, 0))
          }
          ((pos + 1).min(line.text.length()), Some("s"))
        }
      }),
    )
  })
  ignore(state.tokenize_line("~~~demo"))
  let issue = state.raw_line_reader(@tokenizer.Line::new("#42"))
  let plain = state.raw_line_reader(@tokenizer.Line::new("a"))
  assert_eq(issue(0, 0), (1, Some("s link")))
  visit = Some(plain)
  assert_eq(issue(1, 1), (2, Some("s link")))
  assert_true(visit is None)
  ignore(state.raw_line_reader(@tokenizer.Line::new("b"))(0, 0))
  assert_eq(issue(2, 2), (3, Some("s")))
}

///|
test "switching physical GFM streams invalidates both token endpoints" {
  for b in ["x", " ", "# h", "## h", "---"] {
    for whole in [false, true] {
      let state = @gfm.State::new()
      let url = state.raw_line_reader(@tokenizer.Line::new("https://e.co"))
      assert_eq(url(0, 0), (5, Some("link")))
      if whole {
        ignore(state.tokenize_line(b))
      } else {
        ignore(state.raw_line_reader(@tokenizer.Line::new(b))(0, 0))
      }
      assert_eq(url(5, 5), (6, None))
    }
  }
}

///|
test "a custom fence blank callback observes the overlay before its blank transition" {
  for blank in ["", " "] {
    let mut continue_reading : (() -> Unit)? = None
    let state = @gfm.State::new(resolve_fence=_ => {
      Some(
        @markdown.FencedMode::new((line, _) => {
          if line == blank && continue_reading is Some(run) {
            continue_reading = None
            run()
          }
          Array::makei(line.length(), i => {
            start: i,
            end: i + 1,
            style: Some("s"),
          })
        }),
      )
    })
    ignore(state.tokenize_line("~~~unit"))
    let text = "`https://e.co/p"
    let read = state.raw_line_reader(@tokenizer.Line::new(text))
    assert_eq(read(0, 0), (1, Some("s")))
    let seen = []
    continue_reading = Some(() => {
      for i in 1..<text.length() {
        seen.push(read(i, i))
      }
    })
    ignore(state.tokenize_line(blank))
    assert_eq(seen, Array::makei(text.length() - 1, i => (i + 2, Some("s"))))
  }
}

///|
test "a retained reader delegates to the current custom fence after a nested change" {
  let mut switch_fence : (() -> Unit)? = None
  let state = @gfm.State::new(resolve_fence=name => {
    Some(
      @markdown.FencedMode::from_reader(_ => {
        (_, pos) => {
          if name == "one" && switch_fence is Some(change) {
            switch_fence = None
            change()
          }
          (pos + 1, Some(name))
        }
      }),
    )
  })
  ignore(state.tokenize_line("~~~one"))
  switch_fence = Some(() => {
    ignore(state.tokenize_line("~~~"))
    ignore(state.tokenize_line("~~~two"))
  })
  assert_eq(state.tokenize_line("abc").map(t => t.style), [
    Some("one"),
    Some("two"),
    Some("two"),
  ])
}
