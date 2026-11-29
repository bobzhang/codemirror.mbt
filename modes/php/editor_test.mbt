///|
test "PHP dispatches to a custom HTML editor mode before and after a PHP region" {
  @mode.define_mode("php-test-host", (_, _) => {
    @mode.Mode::stateless("php-test-host", s => {
      s.skip_to_end()
      Some("host")
    })
  })
  let m = @php.php_mode(@mode.ModeConfig::new(), {
    name: "php",
    options: { "htmlMode": "php-test-host" },
  })
  let state = @mode.start_state(m)
  let s = @mode.StringStream::new("abc<?php ?>end")
  let out = []
  while !s.eol() {
    s.start = s.pos
    let style = state.token(s)
    out.push((s.current(), style))
  }
  assert_eq(out, [
    ("abc", Some("host")),
    ("<?php", Some("meta")),
    (" ", None),
    ("?>", Some("meta")),
    ("end", Some("host")),
  ])
}

///|
test "PHP closes at a signed raw cursor and preserves a deep context without serialization" {
  let m = @php.php_mode(@mode.ModeConfig::new(), {
    name: "php",
    options: { "startOpen": true },
  })
  let st = @mode.start_state(m)
  let signed = @mode.StringStream::new("\t?>")
  signed.start = -2
  signed.pos = -2
  assert_eq(st.token(signed), Some("meta"))
  assert_eq(signed.pos, 0)
  assert_eq(st.inner_mode().unwrap().0.name, "htmlmixed")
  let nested = @mode.start_state(m)
  let blocks = @mode.StringStream::new("{".repeat(20000))
  while !blocks.eol() {
    blocks.start = blocks.pos
    ignore(nested.token(blocks))
  }
  assert_eq(nested.token(@mode.StringStream::new("?>")), Some("meta"))
}

///|
priv struct InjectedPhp {
  prev : Json
  at_top : Bool
  generation : Int32
}

///|
impl @mode.ModeState for InjectedPhp with fn copy(self) {
  self
}

///|
impl @mode.ModeState for InjectedPhp with fn token(self, stream) {
  ignore(stream.next())
  Some(self.generation.to_string())
}

///|
impl @mode.ModeState for InjectedPhp with fn get(self, key) {
  match key {
    "atTop" => Json::boolean(self.at_top)
    "context" => { "prev": self.prev }
    _ => Json::null()
  }
}

///|
test "PHP islands inspect an injected child's context even when both mode and state define atTop" {
  let original = @mode.mime_spec("text/x-php").unwrap()
  let observed = []
  for at_top in [true, false] {
    let mut generation = 0
    @mode.define_mode("php-island-test-child", (_, _) => {
      let child_mode = @mode.Mode::new("php-island-test-child", _ => {
        generation += 1
        let child : InjectedPhp = {
          prev: if at_top {
            Json::object(Map([]))
          } else {
            Json::null()
          },
          at_top,
          generation,
        }
        child
      })
      child_mode.funcs["atTop"] = child => child.get("atTop")
      child_mode
    })
    @mode.define_mime(
      "text/x-php",
      @mode.ModeSpec::new("php-island-test-child"),
    )
    let st = @mode.start_state(
      @php.php_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("php")),
    )
    @mode.define_mime("text/x-php", original)
    let stream = @mode.StringStream::new("<?php x?><?php y?>")
    while !stream.eol() {
      stream.start = stream.pos
      let style = st.token(stream)
      if stream.current() is ("x" | "y") {
        observed.push(style)
      }
    }
  }
  assert_eq(observed, [Some("1"), Some("1"), Some("1"), Some("2")])
}
