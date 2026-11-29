///|
fn styled(s : @handlebars.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Handlebars paths, helpers, atoms and quoted values share exact offsets" {
  let s = @handlebars.State::new()
  let got = styled(s, "{{#if ../x trueValue this.x foo='😀' 123}}")
  for
    token in [
      ("{{", Some("tag")),
      ("#if", Some("keyword")),
      ("../x", Some("variable-2")),
      ("true", Some("atom")),
      ("Value", Some("variable-2")),
      ("this", Some("keyword")),
      ("'😀'", Some("string")),
      ("123", Some("number")),
      ("}}", Some("tag")),
    ] {
    assert_true(got.contains(token))
  }
}

///|
test "raw expressions and comments retain their delimiter state across lines" {
  let src = "{{{raw\r\n😀}}} {{!-- x\n😀--}}"
  let got = @handlebars.tokenize(src)
  assert_eq(got.length(), 3)
  assert_eq(got[1][0], { start: 0, end: 2, style: None, })
  assert_eq(got[2][0], { start: 0, end: 2, style: Some("comment"), })
  assert_eq(got[2].last().unwrap().style, Some("comment"))
}

///|
test "HTML base resumes around embedded tags on the same line and across lines" {
  let html = @htmlmixed.State::new()
  let s = @handlebars.State::new(base=source => html.line_reader(source))
  let text = "<b title='{{foo}}'>{{#if ok}}😀</b><script>const x={{n}}</script>"
  let got = styled(s, text)
  for
    token in [
      ("b", Some("tag")),
      ("foo", Some("variable-2")),
      ("#if", Some("keyword")),
      ("😀", None),
      ("const", Some("keyword")),
      ("n", Some("variable-2")),
      ("script", Some("tag")),
    ] {
    assert_true(got.contains(token))
  }
  ignore(styled(s, "<div>{{! open"))
  assert_true(styled(s, "comment}}<i>x</i></div>").contains(("i", Some("tag"))))
}

///|
test "JavaScript arrow lookahead positions stay physical across template fragments" {
  let html = @htmlmixed.State::new()
  let s = @handlebars.State::new(base=source => html.line_reader(source))
  ignore(styled(s, "<script>"))
  ignore(styled(s, "const result ="))
  assert_true(
    styled(s, "/* x => */{{!a}}   y;{{!b}}").contains(("y", Some("variable"))),
  )
}

///|
test "incomplete parent paths are one unstyled span" {
  let s = @handlebars.State::new()
  let path = "../".repeat(4000)
  assert_eq(styled(s, "{{" + path + "}}"), [
    ("{{", Some("tag")),
    (path, None),
    ("}}", Some("tag")),
  ])
  assert_true(
    styled(s, "{{../../..//each}}").contains(("/each", Some("keyword"))),
  )
}

///|
test "arrow parameter lookbehind can cross preceding template tags" {
  let html = @htmlmixed.State::new()
  let s = @handlebars.State::new(base=source => html.line_reader(source))
  ignore(styled(s, "<script>"))
  let row = s.tokenize_line("const f=x=>{{!c}}y=>y{{!d}};")
  assert_true(row.contains({ start: 17, end: 18, style: Some("variable"), }))
  assert_true(row.contains({ start: 20, end: 21, style: Some("variable"), }))
}

///|
test "TypeScript return annotation indices match the editor across islands" {
  for annotation in ["T", "T[]", "Box<T>", "{key:T}"] {
    let js = @javascript.State::new(dialect=TypeScript)
    let s = @handlebars.State::new(base=source => js.line_reader(source))
    let text = "const f=x=>{{!a}}(y):" + annotation + "=>y;{{!b}}"
    let ys = styled(s, text).filter(t => t.0 == "y")
    assert_eq(ys, [("y", Some("variable")), ("y", Some("variable"))])
  }
}

///|
test "a Markdown base receives blank lines outside Handlebars tags" {
  let md = @markdown.State::new()
  let s = @handlebars.State::new(base=source => {
    let tokens = md.tokenize_line(source.text)
    pos => {
      for span in tokens {
        if span.start <= pos && pos < span.end {
          break (span.end, span.style)
        }
      } nobreak {
        (source.text.length(), None)
      }
    }
  })
  ignore(styled(s, "*one {{x}}"))
  ignore(styled(s, ""))
  assert_true(styled(s, "two").iter().all(t => t.1 == None))
}

///|
test "standalone HTMLMixed keeps script lookahead inside its closing tag" {
  let html = @htmlmixed.State::new()
  let s = @handlebars.State::new(base=source => html.line_reader(source))
  ignore(styled(s, "<script>"))
  assert_true(
    styled(s, "const f=x=>{{t}} y/z;</script> => {{foo}}").contains(
      ("y", Some("variable")),
    ),
  )
}

///|
test "a Markdown base sees only visible text in the final suffix" {
  for text in ["{{! *one}}two", "{{! *one}}two{{x}}"] {
    let md = @markdown.State::new()
    let s = @handlebars.State::new(base=source => {
      let spans = md.tokenize_line(source.text)
      pos => {
        for span in spans {
          if span.start <= pos && pos < span.end {
            break (span.end, span.style)
          }
        } nobreak {
          (source.text.length(), None)
        }
      }
    })
    assert_true(
      styled(s, text).iter().any(t => t.0.contains("two") && t.1 == None),
    )
  }
}
