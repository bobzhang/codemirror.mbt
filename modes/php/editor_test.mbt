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
