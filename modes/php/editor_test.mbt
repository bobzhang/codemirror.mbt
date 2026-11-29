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
