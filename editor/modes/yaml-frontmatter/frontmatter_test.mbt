///|
test "YAML delimiters hand the rest of a closing line and SETEXT lookahead to GFM" {
  let text = "---\ntitle: 😀\n--- *tail*\nHeading\n======="
  let lines = @yaml_frontmatter.tokenize(text)
  assert_true(lines[1].any(t => t.style == Some("atom")))
  assert_true(lines[2].any(t => t.start >= 3 && t.style == Some("em")))
  assert_true(lines[3].any(t => t.style == Some("header header-1")))
  assert_true(lines[4].any(t => t.style == Some("header header-1")))
}

///|
test "a configurable body receives absolute positions, blank lines and physical lookahead" {
  let calls = []
  let mut blanks = 0
  let body = @yaml_frontmatter.BodyMode::new(
    (line, after) => {
      (start, pos) => {
        calls.push((line.text, after, start, pos))
        (line.text.length(), Some("base"))
      }
    },
    blank=_ => blanks += 1,
    indent=(_, _) => Some(9),
  )
  let state = @yaml_frontmatter.State::new(body~)
  ignore(state.tokenize_line(""))
  ignore(state.tokenize_line("---"))
  assert_eq(state.indent(""), None)
  ignore(state.tokenize_line(""))
  let close = state.tokenize_line("... suffix", next_line="after")
  assert_eq(close.last().unwrap(), { start: 3, end: 10, style: Some("base"), })
  assert_eq(calls, [("... suffix", Some("after"), 3, 3)])
  assert_eq(state.indent(""), Some(9))
  assert_eq(blanks, 1)
}

///|
test "a body that has started no longer recognizes a YAML opening marker" {
  let state = @yaml_frontmatter.State::new()
  ignore(state.tokenize_line("first paragraph"))
  let lines = state.tokenize_line("---")
  assert_true(
    lines.any(t => t.style == Some("hr") || t.style == Some("header header-2")),
  )
}

///|
test "an injected GFM fence recognizes the same HTTP body as the browser registry" {
  let gfm = @gfm.State::new(resolve_fence=name => {
    guard name == "http" else { return None }
    let http = @http.State::new()
    Some(@markdown.FencedMode::new((line, _) => http.tokenize_line(line)))
  })
  let body = @yaml_frontmatter.BodyMode::new(
    (source, next) => gfm.raw_line_reader(source, next_line?=next),
    blank=tab_size => ignore(gfm.tokenize_line("", tab_size~)),
  )
  let result = @yaml_frontmatter.tokenize("```http://e.co\"\nhello", body~)
  assert_eq(result[1], [{ start: 0, end: 5, style: Some("error"), }])
}

///|
test "a GFM custom fence observes sparse white-space lines and following state through frontmatter" {
  let calls = []
  let gfm = @gfm.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::new((line, _) => {
        calls.push(line)
        if line == "    " {
          [{ start: 1, end: 2, style: Some("space"), }]
        } else {
          [
            {
              start: 0,
              end: line.length(),
              style: Some(calls.length().to_string()),
            },
          ]
        }
      }),
    )
  })
  let body = @yaml_frontmatter.BodyMode::new((source, next) => {
    gfm.raw_line_reader(source, next_line?=next)
  })
  let state = @yaml_frontmatter.State::new(body~)
  ignore(state.tokenize_line("~~~demo"))
  let spaces = state.tokenize_line("    ")
  assert_eq(spaces, [
    { start: 0, end: 1, style: None, },
    { start: 1, end: 2, style: Some("space"), },
    { start: 2, end: 4, style: None, },
  ])
  assert_eq(state.tokenize_line("x")[0].style, Some("2"))
  assert_eq(calls, ["    ", "x"])
}

///|
#cfg(target="js")
test "an embedded signed opening-marker cursor uses the upstream substring length" {
  let state = @mode.start_state(
    @yaml_frontmatter.yaml_frontmatter_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("yaml-frontmatter"),
    ),
  )
  let stream = @mode.StringStream::new("x---")
  stream.start = -3
  stream.pos = -3
  ignore(state.token(stream))
  assert_eq(state.inner_mode().unwrap().0.name, "yaml")
}

///|
test "a custom body can rewind a token into its predecessor" {
  let calls = []
  let st = @yaml_frontmatter.State::new(
    body=@yaml_frontmatter.BodyMode::new((_, _) => {
      (start, pos) => {
        calls.push((start, pos))
        if start == 1 && pos == 1 {
          (0, None)
        } else {
          (start + 1, Some("body"))
        }
      }
    }),
  )
  assert_eq(st.tokenize_line("xy").map(t => t.style), [
    Some("body"),
    Some("body"),
  ])
  assert_eq(calls, [(0, 0), (1, 1), (1, 0)])
}

///|
test "a GFM fence receives the caller's tab width for empty body lines" {
  let calls = []
  let gfm = @gfm.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::new((line, size) => {
        calls.push((line, size))
        if line.is_empty() {
          []
        } else {
          [
            {
              start: 0,
              end: line.length(),
              style: Some(calls[0].1.to_string()),
            },
          ]
        }
      }),
    )
  })
  let st = @yaml_frontmatter.State::new(
    body=@yaml_frontmatter.BodyMode::new(
      (line, next) => gfm.raw_line_reader(line, next_line?=next),
      blank=tab_size => ignore(gfm.tokenize_line("", tab_size~)),
    ),
  )
  ignore(st.tokenize_line("~~~demo", tab_size=4))
  ignore(st.tokenize_line("", tab_size=4))
  assert_eq(st.tokenize_line("x", tab_size=4)[0].style, Some("4"))
  assert_eq(calls, [("", 4), ("x", 4)])
}
