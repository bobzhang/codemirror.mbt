///|
fn styles(spans : Array[@tokenizer.Span]) -> Array[String?] {
  spans.map(s => s.style)
}

///|
test "SETEXT headings use the following physical line and leave a new paragraph unstyled" {
  let parsed = @markdown.tokenize("Title\r\n=====\n\nSecond\n---\n\nNext")
  assert_eq(styles(parsed[0]), [Some("header header-1")])
  assert_eq(styles(parsed[1]), [Some("header header-1")])
  assert_eq(styles(parsed[3]), [Some("header header-2")])
  assert_eq(styles(parsed[4]), [Some("header header-2")])
  assert_eq(styles(parsed[6]), [None])
  let s = @markdown.State::new()
  assert_eq(
    styles(s.tokenize_line("Title", next_line="=====")),
    styles(parsed[0]),
  )
}

///|
test "nested HTML resumes Markdown emphasis only after the enclosing element closes" {
  let s = @markdown.State::new()
  assert_true(styles(s.tokenize_line("<div><em>")).contains(Some("tag")))
  assert_true(
    !styles(s.tokenize_line("**inside**</em>")).contains(Some("strong")),
  )
  let next = s.tokenize_line("</div> **outside**")
  assert_true(styles(next).contains(Some("strong")))
  let scripts = s.tokenize_line("<script>const x='😀'</script> *after*")
  assert_true(styles(scripts).contains(Some("keyword")))
  assert_true(styles(scripts).contains(Some("em")))
}

///|
test "fence resolver adapts the existing stateful CMake line scanner and closes before delegation" {
  let mut created = 0
  let s = @markdown.State::new(resolve_fence=name => {
    if name != "cmake" {
      return None
    }
    created += 1
    let cm = @cmake.State::new()
    Some(@markdown.FencedMode::new((line, _) => cm.tokenize_line(line)))
  })
  ignore(s.tokenize_line("```cmake"))
  assert_true(styles(s.tokenize_line("set(VAR \"start")).contains(Some("def")))
  assert_true(styles(s.tokenize_line("continued\")")).contains(Some("string")))
  assert_eq(styles(s.tokenize_line("```")), [Some("comment")])
  assert_true(styles(s.tokenize_line("*emphasis*")).contains(Some("em")))
  ignore(s.tokenize_line("```unknown"))
  assert_eq(styles(s.tokenize_line("*still fenced*")), [Some("comment")])
  ignore(s.tokenize_line("```"))
  ignore(s.tokenize_line("~~~cmake"))
  assert_eq(created, 2)
}

///|
test "astral text and escaped characters have scalar-aligned UTF-16 spans" {
  let line = "😀*😀* \\😀 end"
  let spans = @markdown.State::new().tokenize_line(line)
  assert_eq(spans.last().unwrap().end, line.length())
  for span in spans {
    assert_false(line.get(span.start) is Some(0xDC00..<=0xDFFF))
    assert_false(line.get(span.end) is Some(0xDC00..<=0xDFFF))
  }
}

///|
test "email links preserve one body span when the first scalar is astral" {
  let tokens = @markdown.State::new().tokenize_line("<😀@x>")
  assert_eq(tokens.map(t => (t.start, t.end, t.style)), [
    (0, 1, Some("link")),
    (1, 5, Some("link")),
    (5, 6, Some("link")),
  ])
}

///|
test "a sparse fenced lexer leaves indentation available to Markdown closing fences" {
  let s = @markdown.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::new((line, _) => {
        if line == "  ```" {
          [{ start: 2, end: 5, style: Some("string"), }]
        } else {
          []
        }
      }),
    )
  })
  ignore(s.tokenize_line("```sparse"))
  assert_eq(styles(s.tokenize_line("  ```")), [None, Some("comment")])
  assert_true(styles(s.tokenize_line("*paragraph*")).contains(Some("em")))
}

///|
test "empty and whole-line custom tokens cannot hide a Markdown closer" {
  for ignore_line in [true, false] {
    let s = @markdown.State::new(resolve_fence=_ => {
      Some(
        @markdown.FencedMode::new((line, _) => {
          if ignore_line {
            []
          } else {
            [{ start: 0, end: line.length(), style: Some("string"), }]
          }
        }),
      )
    })
    ignore(s.tokenize_line("~~~custom"))
    assert_eq(styles(s.tokenize_line("  ~~~")), [None, Some("comment")])
    assert_true(styles(s.tokenize_line("*paragraph*")).contains(Some("em")))
  }
}

///|
test "HTML block and fence indentation receive the complete physical line" {
  for prefix in ["", "```html"] {
    let s = @markdown.State::new()
    if prefix != "" {
      ignore(s.tokenize_line(prefix))
    }
    ignore(s.tokenize_line("<!-- open"))
    assert_eq(s.indent("continued", full_line="    continued"), Some(4))
  }
}

///|
test "continued link titles may backtrack into leading whitespace for their body" {
  let s = @markdown.State::new()
  ignore(s.tokenize_line("[r]: u"))
  let tokens = s.tokenize_line("A \t B")
  assert_true(
    tokens.map(t => (t.start, t.end, t.style)).contains((1, 4, Some("string"))),
  )
}

///|
test "only a line-initial fence within three columns closes even inside a child comment" {
  for
    (prefix, closes) in [
      ("", true),
      (" ", true),
      ("  ", true),
      ("   ", true),
      ("    ", false),
      ("\t", false),
      ("x", false),
      ("\u{B}", false),
      ("\u{A0}", false),
      ("\u{2028}", false),
    ] {
    let s = @markdown.State::new()
    ignore(s.tokenize_line("~~~javascript"))
    ignore(s.tokenize_line("/* open"))
    ignore(s.tokenize_line(prefix + "~~~"))
    let following = styles(s.tokenize_line("*paragraph*"))
    assert_eq(following.contains(Some("em")), closes)
    if !closes {
      assert_true(following.contains(Some("comment")))
    }
  }
}

///|
test "closer indentation is relative to list content and counts a tab as four" {
  for
    (prefix, closes) in [
      ("  ", true),
      ("\t", true),
      ("     ", true),
      ("      ", false),
    ] {
    let s = @markdown.State::new()
    ignore(s.tokenize_line("- item"))
    ignore(s.tokenize_line("  ~~~javascript"))
    ignore(s.tokenize_line("  /* open"))
    ignore(s.tokenize_line(prefix + "~~~"))
    assert_eq(
      styles(s.tokenize_line("  *paragraph*"))
      .iter()
      .any(style => style is Some(value) && value.contains("em")),
      closes,
    )
  }
}

///|
test "implicit exit from an unknown list fence retains the formatting style" {
  let s = @markdown.State::new(options={
    "highlightFormatting": Json::boolean(true),
  })
  ignore(s.tokenize_line("- item"))
  ignore(s.tokenize_line("  ~~~unknown"))
  assert_eq(styles(s.tokenize_line("outside")), [
    Some("formatting formatting-code-block"),
  ])
}

///|
test "a known child in a list recognizes a dedented explicit closer" {
  for prefix in ["", " "] {
    let s = @markdown.State::new()
    ignore(s.tokenize_line("- item"))
    ignore(s.tokenize_line("  ~~~javascript"))
    ignore(s.tokenize_line("  /* open"))
    ignore(s.tokenize_line(prefix + "~~~"))
    assert_true(styles(s.tokenize_line("*next*")).contains(Some("em")))
  }
}

///|
test "HTML indentation uses Markdown's token start after a failed seven-hash heading" {
  let s = @markdown.State::new()
  ignore(s.tokenize_line("####### <div"))
  assert_eq(s.indent("id=x"), Some(5))
}

///|
test "embedded CSS preserves the raw styles on either side of an astral boundary" {
  for prefix in [["<style>"], ["~~~css"], ["~~~html", "<style>"]] {
    let s = @markdown.State::new()
    for line in prefix {
      ignore(s.tokenize_line(line))
    }
    let row = s.tokenize_line("😀f()")
    assert_eq(row[0], { start: 0, end: 2, style: None, })
    assert_eq(row[1], { start: 2, end: 3, style: Some("variable callee"), })
  }
}

///|
test "raw HTML script lookahead matches the editor up to its clipped token boundary" {
  for prefix in [[], ["~~~html"]] {
    let md = @markdown.State::new()
    for line in prefix {
      ignore(md.tokenize_line(line))
    }
    let row = md.tokenize_line("<script>async /*</script>*/ f")
    assert_true(row.contains({ start: 8, end: 13, style: Some("keyword"), }))
    assert_true(row.contains({ start: 14, end: 16, style: Some("comment"), }))
  }
}

///|
test "a stateful custom fence sees blank content lines but not its closer" {
  let seen = []
  let md = @markdown.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::new((line, _) => {
        seen.push(line)
        if line.is_empty() {
          []
        } else {
          [{ start: 0, end: line.length(), style: Some("string"), }]
        }
      }),
    )
  })
  ignore(md.tokenize_line("- item"))
  ignore(md.tokenize_line("  ~~~custom"))
  assert_eq(styles(md.tokenize_line("  ")), [Some("string")])
  assert_eq(md.tokenize_line(""), [])
  ignore(md.tokenize_line("  x"))
  ignore(md.tokenize_line("  ~~~"))
  assert_eq(seen, ["  ", "", "  x"])
}

///|
test "long failed link bodies and trailing spaces preserve each raw token" {
  let s = @markdown.State::new()
  let prefix = "[x]("
  let body = "a".repeat(2000)
  let link = s.tokenize_line(prefix + body + "\\) tail [ok](z)")
  assert_true(
    link.contains({ start: 100, end: 101, style: Some("string url"), }),
  )
  assert_eq(
    link.last().unwrap().end,
    (prefix + body + "\\) tail [ok](z)").length(),
  )
  let spaces = s.tokenize_line("x" + " ".repeat(2000))
  assert_eq(spaces.length(), 2001)
  assert_eq(spaces.last().unwrap().style, Some("trailing-space-new-line"))
}

///|
test "fences resolve built-in dialect names and registered MIME aliases" {
  for
    (canonical, aliases, text) in [
      (
        "javascript",
        [
          "text/ecmascript", "application/ecmascript", "application/x-javascript",
          "node", "ecmascript",
        ],
        "const n = 12",
      ),
      (
        "json",
        [
          "application/x-json", "application/manifest+json", "application/custom+json",
          "json5",
        ],
        "{\"key\": true}",
      ),
      ("jsonld", ["application/ld+json", "JSON-LD"], "{\"@id\": \"an:id\"}"),
      (
        "ts",
        ["text/typescript", "application/typescript"],
        "interface I {field: string}",
      ),
      ("scss", ["text/x-scss"], "$blue: #00f;"),
      ("less", ["text/x-less"], "@blue: #00f;"),
      ("html", ["xhtml", "text/html"], "<b>text</b>"),
    ] {
    let highlight = (name : String) => {
      let state = @markdown.State::new()
      ignore(state.tokenize_line("~~~" + name))
      state.tokenize_line(text)
    }
    let expected = highlight(canonical)
    assert_true(expected.length() > 1)
    for name in aliases {
      assert_eq(highlight(name), expected)
    }
  }
}

///|
test "fence defaults fold display names while preserving the case of MIME keys" {
  let parse = (name : String, line : String) => {
    let s = @markdown.State::new(options={
      "fencedCodeBlockDefaultMode": Json::string(name),
    })
    ignore(s.tokenize_line("~~~"))
    s.tokenize_line(line)
  }
  let json = "{\"@id\":\"x\"}"
  assert_eq(parse("Application/ld+json", json), parse("application/json", json))
  assert_true(
    parse("application/ld+json", json) != parse("application/json", json),
  )
  let stylesheet = "@def COLOR #fff;"
  assert_eq(
    parse("Closure Stylesheets (GSS)", stylesheet),
    parse("text/x-gss", stylesheet),
  )
  assert_true(parse("text/x-gss", stylesheet).length() > 1)
  assert_eq(styles(parse("TEXT/CSS", "x {}")), [Some("comment")])
}

///|
test "a custom fence receives the caller's tab size on blank and nonblank content" {
  let sizes = []
  let st = @markdown.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::new((_, size) => {
        sizes.push(size)
        []
      }),
    )
  })
  for line in ["```custom", "hi", "", "```"] {
    ignore(st.tokenize_line(line, tab_size=0))
  }
  assert_eq(sizes, [0, 0])
}

///|
test "raw whole-line fences keep sparse whitespace styles and following state" {
  let calls = []
  let md = @markdown.State::new(resolve_fence=_ => {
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
  ignore(md.tokenize_line("~~~demo"))
  let spaces = md.raw_line_reader(@tokenizer.Line::new("    "))
  assert_eq(calls.length(), 0)
  assert_eq(spaces(0, 0), (1, None))
  assert_eq(spaces(1, 1), (2, Some("space")))
  assert_eq(spaces(2, 2), (4, None))
  assert_eq(spaces(1, 1), (2, Some("space")))
  assert_eq(md.raw_line_reader(@tokenizer.Line::new("x"))(0, 0), (1, Some("2")))
  assert_eq(calls, ["    ", "x"])
}

///|
test "incremental fences preserve the cursor after rewinding into a previous token" {
  let calls = []
  let md = @markdown.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::from_reader(_ => {
        (start, pos) => {
          calls.push((start, pos))
          if start == 1 && pos == 1 {
            (0, None)
          } else {
            (start + 1, Some("child"))
          }
        }
      }),
    )
  })
  ignore(md.tokenize_line("~~~demo"))
  let result = md.tokenize_line("xy")
  assert_eq(calls, [(0, 0), (1, 1), (1, 0)])
  assert_eq(result.last().unwrap().style, Some("child"))
}

///|
test "a bounded Markdown fence respects the physical and virtual start" {
  for
    (text, cut, origin, expected) in [
      ("{{x}}  ~~~", 5, 0, "comment"),
      ("{{x}}  ~~~", 5, 5, "em"),
      ("    ~~~", 3, 0, "comment"),
    ] {
    let md = @markdown.State::new()
    ignore(md.tokenize_line("~~~javascript"))
    ignore(md.tokenize_line("/*"))
    let line = @tokenizer.Line::new(text, start=origin).segment(
      cut,
      text.length(),
    )
    let read = md.raw_line_reader(line)
    for pos = 0; pos < line.text.length(); {
      let (end, _) = read(pos, pos)
      assert_true(end > pos)
      continue end
    }
    assert_eq(md.tokenize_line("*next*")[0].style, Some(expected))
  }
}

///|
test "bounded emphasis and SETEXT consult the physical prefix" {
  let s = @markdown.State::new()
  let r = s.raw_line_reader(@tokenizer.Line::new("a_b_c").segment(1, 5))
  assert_eq(r(0, 0).1, None)
  let heading = @markdown.State::new().raw_line_reader(
    @tokenizer.Line::new("x[id]: /u").segment(1, 9),
    next_line="===",
  )
  assert_eq(heading(0, 0).1, Some("header header-1"))
}

///|
test "incremental Markdown fences only advance on delegated tokens" {
  let seen = []
  let md = @markdown.State::new(resolve_fence=_ => {
    Some(
      @markdown.FencedMode::from_reader(source => {
        (_, _) => {
          seen.push(source.text)
          (source.text.length(), Some("child"))
        }
      }),
    )
  })
  for line in ["~~~custom", "a", "   ", "", "b", "~~~"] {
    ignore(md.tokenize_line(line))
  }
  assert_eq(seen, ["a", "b"])
}

///|
test "a fenced JavaScript callback rewinds before its fragment" {
  let md = @markdown.State::new()
  ignore(md.tokenize_line("~~~javascript"))
  let r = md.raw_line_reader(
    @tokenizer.Line::new("name.ignored", start=2).segment(1, 4),
  )
  assert_eq(r(-2, -1), (3, Some("variable")))
}

///|
test "a custom Markdown fence keeps its callback when a bounded reader rewinds" {
  for cut in [0, 1] {
    let opens = []
    let md = @markdown.State::new(resolve_fence=_ => {
      Some(
        @markdown.FencedMode::from_reader(source => {
          opens.push(source.text)
          let mut pending = false
          (start, pos) => {
            if pos == start {
              pending = true
              (pos - 1, None)
            } else {
              (start + 1, Some(if pending { "resumed" } else { "fresh" }))
            }
          }
        }),
      )
    })
    ignore(md.tokenize_line("~~~custom"))
    let read = md.raw_line_reader(@tokenizer.Line::new("abc!").segment(cut, 3))
    let start = 1 - cut
    let (rewound, _) = read(start, start)
    assert_eq(read(start, rewound), (2 - cut, Some("resumed")))
    assert_eq(opens, [if cut == 0 { "abc" } else { "bc" }])
  }
}

///|
test "a Markdown definition depends on the visible right edge" {
  let doc = " [x]: a\u2028z"
  let physical = @tokenizer.Line::new(doc)
  let state = @markdown.State::new()
  let independent = @markdown.State::new()
  for right in [2, 5, 8, 6, 4, 7] {
    let source = physical.segment(right - 1, right)
    let read = state.raw_line_reader(
      source,
      next_line="===",
      detached_stream=true,
    )
    let (_, style) = read(0, 0)
    let reference = independent.raw_line_reader(
      @tokenizer.Line::new(doc.unsafe_view(start=0, end=right).to_owned()),
      next_line="===",
      detached_stream=true,
    )
    assert_eq(style, reference(right - 1, right - 1).1, msg=right.to_string())
  }
}

///|
test "plain fences use the opener's whitespace and a delegated mode retains its callbacks" {
  for ws in ["\u{A0}", "\u{2003}", "\u{B}", "\u{2028}"] {
    let plain = @markdown.State::new()
    ignore(plain.tokenize_line(ws + "~~~"))
    ignore(plain.tokenize_line("body"))
    ignore(plain.tokenize_line(ws + "~~~"))
    assert_true(styles(plain.tokenize_line("*after*")).contains(Some("em")))
    let js = @markdown.State::new()
    ignore(js.tokenize_line("~~~javascript"))
    ignore(js.tokenize_line(ws + "~~~"))
    assert_true(styles(js.tokenize_line("*after*")).contains(Some("em")))
  }
}

///|
test "a custom fenced reader can delegate a rewind to the physical JavaScript prefix" {
  for cut in [0, 1] {
    let js = @javascript.State::new()
    let opened = []
    let md = @markdown.State::new(resolve_fence=_ => {
      Some(
        @markdown.FencedMode::from_reader(source => {
          opened.push(source.text)
          let view = source.physical_view()
          let offset = view.start_offset()
          let scan = js.raw_line_reader(source)
          (start, pos) => {
            if start == pos && offset + pos == 1 && view.data().has_prefix("/*") {
              (pos - 1, None)
            } else if pos < 0 && offset + pos >= 0 {
              // This custom reader chose to rewind beyond its own input.
              let prefix = view
                .data()
                .unsafe_view(start=0, end=offset + view.length())
              let read = js.raw_line_reader(
                @tokenizer.Line::new(
                  prefix.to_owned(),
                  start=source.start + offset,
                  tab_size=source.tab_size(),
                ),
              )
              let (end, style) = read(offset + start, offset + pos)
              (end - offset, style)
            } else {
              scan(start, pos)
            }
          }
        }),
      )
    })
    ignore(md.tokenize_line("~~~wrapped"))
    let read = md.raw_line_reader(
      @tokenizer.Line::new("/*abc!").segment(cut, 5),
    )
    let start = 1 - cut
    let (rewound, _) = read(start, start)
    assert_eq(read(start, rewound), (5 - cut, Some("comment")))
    assert_eq(md.tokenize_line("z")[0].style, Some("comment"))
    assert_eq(opened, [if cut == 0 { "/*abc" } else { "*abc" }, "z"])
  }
}

///|
test "a built-in JavaScript fence handles a physical rewind and its next comment line" {
  let md = @markdown.State::new()
  ignore(md.tokenize_line("~~~javascript"))
  let read = md.raw_line_reader(@tokenizer.Line::new("/*abc!").segment(1, 5))
  assert_eq(read(0, -1), (4, Some("comment")))
  assert_eq(md.tokenize_line("z")[0].style, Some("comment"))
}

///|
test "JavaScript fences skip comment closers inside a string" {
  let s = @markdown.State::new()
  ignore(s.tokenize_line("~~~javascript"))
  let text = "/*a*/'" + "*/".repeat(1024) + "'/*b*/"
  let spans = s.tokenize_line(text)
  assert_eq(styles(spans), [Some("comment"), Some("string"), Some("comment")])
  assert_eq(spans[1].start, 5)
  assert_eq(spans[1].end, text.length() - 5)
}

///|
test "HTML routing follows the text returned by the host child" {
  let start = @markdown.host_mode({}, () => 1, _ => None, _ => false, false)
  for
    (replacement, active) in [
      ("<div markdown=1 ", Some(1)),
      ("<div markdown=1>", None),
    ] {
    let state = start()
    let mut line = "<div markdown=1>"
    ignore(
      state.read(() => line, 0, 0, 0, false, () => 0, () => None, (_, from, _) => {
        line = replacement
        (from, line.length(), Some("tag"))
      }),
    )
    assert_eq(state.active_child(), active)
  }
}
