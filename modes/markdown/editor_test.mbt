///|
test "copying after the indent of a closer can resume on a different JavaScript line" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  let line = @mode.StringStream::new("~~~javascript")
  assert_eq(state.token(line), Some("comment"))
  let closer = @mode.StringStream::new("  ~~~")
  assert_eq(state.token(closer), None)
  assert_eq(closer.pos, 2)
  let fork = state.copy()
  let replacement = @mode.StringStream::new("const x = 1")
  assert_eq(fork.token(replacement), Some("keyword"))
  assert_eq(replacement.pos, 5)
  closer.start = closer.pos
  assert_eq(state.token(closer), Some("comment"))
}

///|
test "plain fences expose the actual closing line indentation" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  ignore(state.token(@mode.StringStream::new("~~~")))
  let closer = @mode.StringStream::new("   ~~~")
  ignore(state.token(closer))
  assert_eq(state.get("indentation"), Json::number(3))
}

///|
test "a parent-consumed prefix participates in closing-fence eligibility" {
  fn run(text : String, pos : Int32, logical_start : Int32) -> String? {
    let state = @mode.start_state(
      @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
    )
    ignore(state.token(@mode.StringStream::new("~~~javascript")))
    ignore(state.token(@mode.StringStream::new("/*")))
    let line = @mode.StringStream::new(text)
    line.line_start = logical_start
    line.start = pos
    line.pos = pos
    while !line.eol() {
      line.start = line.pos
      ignore(state.token(line))
    }
    state.token(@mode.StringStream::new("*next*"))
  }
  assert_eq(run("{{x}}  ~~~", 5, 0), Some("comment"))
  assert_eq(run("    ~~~", 3, 0), Some("comment"))
  assert_eq(run("{{x}}  ~~~", 5, 5), Some("em"))
  assert_eq(run("  ~~~", 0, 2), Some("em"))
  assert_eq(run("xx~~~", 0, 2), Some("comment"))
}

///|
test "a host can replace fence text at every split in the permitted indentation" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("markdown"),
  )
  for cut in 0..<=3 {
    for indent in cut..<=4 {
      for
        (before, after, valid) in [
          ("~~", "~~~", true),
          ("~~~ + x", "~~~", true),
          ("~~~", "~~ + x", false),
        ] {
        // The host can also rewind a callback to an earlier split of this stream.
        let state = @mode.start_state(mode)
        ignore(state.token(@mode.StringStream::new("~~~unknown")))
        let stream = @mode.StringStream::new("   " + before)
        ignore(state.token(stream))
        let copy = state.copy()
        stream.string = " ".repeat(indent) + after
        for current in [state, copy] {
          stream.pos = cut
          while !stream.eol() {
            stream.start = stream.pos
            ignore(current.token(stream))
            assert_true(stream.pos > stream.start)
          }
          let next = current.token(@mode.StringStream::new("*next*"))
          assert_eq(
            next,
            Some(if valid && indent <= 3 { "em" } else { "comment" }),
          )
        }
      }
    }
  }
}

///|
test "shortening the visible input behind a link cursor keeps its raw position" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  let line = @mode.StringStream::new("[x](y)")
  while line.pos < 3 {
    line.start = line.pos
    ignore(state.token(line))
  }
  line.start = line.pos
  line.string = "[x"
  assert_eq(state.token(line), Some("error"))
  assert_eq(line.pos, 3)
}

///|
test "negative raw starts use slice semantics for an HTML markdown attribute" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  let line = @mode.StringStream::new("<div markdown=1>")
  line.start = -1
  while !line.eol() {
    ignore(state.token(line))
    line.start = line.pos
  }
  assert_eq(state.token(@mode.StringStream::new("*text*")), None)
}

///|
test "a continued link title can begin in a parent's virtual prefix" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  let definition = @mode.StringStream::new("[r]: u")
  while !definition.eol() {
    definition.start = definition.pos
    ignore(state.token(definition))
  }
  let line = @mode.StringStream::new("**")
  line.pos = -2
  assert_eq(state.token(line), Some("string"))
  assert_eq(line.pos, 0)
}

///|
test "a closing fence consumes its suffix relative to a signed stream position" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("markdown")),
  )
  ignore(state.token(@mode.StringStream::new("~~~")))
  let closer = @mode.StringStream::new("~~~")
  closer.pos = -3
  assert_eq(state.token(closer), Some("comment"))
  assert_eq(closer.pos, 0)
  assert_eq(state.token(@mode.StringStream::new("*after*")), Some("em"))
}
