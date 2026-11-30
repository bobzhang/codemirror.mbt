///|
fn words(s : @vue.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Vue uses HTML with a mustache overlay, then resumes JavaScript and CSS" {
  let s = @vue.State::new()
  ignore(words(s, "<template>"))
  let template = words(s, "<b>{{ 😀 + name }}</b>")
  assert_true(template.contains(("{{ 😀 + name }}", Some("meta mustache"))))
  ignore(words(s, "</template><script type='text/ecmascript-2024'>"))
  assert_true(words(s, "const x = 1").contains(("const", Some("keyword"))))
  ignore(words(s, "</script><style lang='SCSS'>"))
  assert_true(words(s, "$value: red;").contains(("$value", Some("variable-2"))))
}

///|
test "a multiline style tag keeps the attribute boundary used by the editor" {
  for (space, is_scss) in [("", false), (" ", true)] {
    let state = @vue.State::new()
    ignore(words(state, "<style"))
    ignore(words(state, space + "lang='scss'>"))
    assert_eq(
      words(state, "$value: red;").contains(("$value", Some("variable-2"))),
      is_scss,
    )
  }
}

///|
test "Vue tag rules preserve MIME priority, recursive templates and CoffeeScript" {
  let s = @vue.State::new()
  ignore(
    words(
      s, "<template lang='vue-template'><script type='text/x-coffeescript'>",
    ),
  )
  let code = words(s, "square = (x) -> x * x")
  assert_true(code.contains(("square", Some("variable"))))
  ignore(words(s, "</script></template><template lang='handlebars'>"))
  let tags = words(s, "{{#if ready}}😀{{/if}}")
  assert_true(tags.contains(("#if", Some("keyword"))))
  assert_true(tags.contains(("ready", Some("variable-2"))))
}

///|
test "a standalone Pug reader receives its own physical lines and indentation" {
  let requested = []
  let s = @vue.State::new(resolve_mode=(name, base) => {
    requested.push((name, base))
    guard name == "pug" else { return None }
    Some(
      @htmlmixed.EmbeddedMode::new(
        line => (_, _) => (line.text.length(), Some("custom-pug")),
        indent=(_, _) => Some(7),
      ),
    )
  })
  ignore(words(s, "<template lang='PUG'>"))
  assert_eq(words(s, "p Hello"), [("p Hello", Some("custom-pug"))])
  assert_eq(s.indent("p next"), Some(7))
  ignore(words(s, "</template>"))
  assert_eq(requested.length(), 1)
  assert_eq(requested[0].0, "pug")
}

///|
test "JS line separators cannot close a mustache and one unmatched brace can start the next match" {
  let s = @vue.State::new()
  ignore(words(s, "<template>"))
  let out = words(s, "{{broken\u2028{{ok}} finally }}")
  assert_true(out.contains(("{{ok}}", Some("meta mustache"))))
  assert_false(
    out.any(t => t.0.contains("broken") && t.1 == Some("meta mustache")),
  )
  let long = "{".repeat(4096)
  assert_eq(s.tokenize_line(long).last().unwrap().end, long.length())
}

///|
test "unclosed sibling template sections share physical lookahead" {
  let line = "<template>{{x</template>".repeat(512)
  let s = @vue.State::new()
  let result = s.tokenize_line(line)
  assert_eq(result.last().unwrap().end, line.length())
  assert_false(result.any(t => t.style == Some("meta mustache")))
  let far = words(@vue.State::new(), "<template>{{x</template>}}")
  assert_true(far.contains(("{{x", Some("meta mustache"))))
}

///|
test "a custom template can rewind into the previous token" {
  let calls = []
  let state = @vue.State::new(resolve_mode=(name, _) => {
    guard name == "pug" else { return None }
    Some(
      @htmlmixed.EmbeddedMode::new(_ => {
        (start, pos) => {
          calls.push((start, pos))
          if start == 1 && pos == start {
            (0, None)
          } else {
            (start + 1, Some("pug"))
          }
        }
      }),
    )
  })
  ignore(words(state, "<template lang='pug'>"))
  assert_eq(words(state, "xy"), [("x", Some("pug")), ("y", Some("pug"))])
  assert_eq(calls, [(0, 0), (1, 1), (1, 0)])
}

///|
test "Unicode custom tags release following HTML at the literal closing name" {
  for
    (name, opening, closing, content) in [
      ("x-é", "x-é", "x-É", "inside"),
      ("x-é", "x-É", "x-É", "inside"),
      ("x-ς", "x-ς", "x-Σ", "inside"),
      ("x-s", "x-S", "x-s", "before</x-ſ>after"),
      ("x-ß", "x-ß", "x-ß", "before</x-ẞ>after"),
      ("x-𐐨", "x-𐐀", "x-𐐨", "before</x-𐐀>after"),
    ] {
    let state = @vue.State::new(resolve_mode=(requested, _) => {
      guard requested == "pug" else { return None }
      let tag : @htmlmixed.TagFactory = (_, _) => {
        Some(
          @htmlmixed.EmbeddedMode::new(source => {
            (_, _) => (source.text.length(), Some("leaf"))
          }),
        )
      }
      Some(@htmlmixed.with_tags(Map([(name, tag)])))
    })
    ignore(words(state, "<template lang='pug'>"))
    let line = "<" + opening + ">" + content + "</" + closing + "><b>ok</b>"
    let tokens = words(state, line)
    assert_true(tokens.contains((content, Some("leaf"))), msg=line)
    assert_true(tokens.contains(("b", Some("tag"))), msg=line)
    assert_true(tokens.contains(("ok", None)), msg=line)
    assert_true(words(state, "<i>next</i>").contains(("next", None)), msg=line)
  }
}
