///|
fn start(
  options~ : @mode.ModeConfig = @mode.ModeConfig::new(),
) -> (@mode.Mode, &@mode.ModeState) {
  let mode = @mode.get_mode(options, @mode.ModeSpec::new("rocq"))
  (mode, @mode.start_state(mode))
}

///|
test "the electric input matcher agrees with its pattern" {
  let ei = start().0.electric_input.unwrap()
  for
    entry in [
      ("", false),
      ("  }", true),
      ("}}", false),
      (" -", true),
      ("--", true),
      ("-+", false),
      ("+++", true),
      ("*", true),
      ("- x", false),
      ("end", true),
      ("ends", false),
      ("  Qed.", true),
      ("Qed", false),
      ("Admitted.", true),
      ("x Qed.", false),
    ] {
    let (text, expected) = entry
    assert_eq(is_electric_input(text), expected, msg=text)
    assert_eq(ei.matches(text), expected, msg=text)
  }
}

///|
/// Bullets are placed by the column of the token, which the stream measures
/// with tabs and from the start of the mode's own part of the line.
test "bullets use the columns of the stream" {
  let (_, state) = start()
  for line in ["Goal True.", "Proof.", "\t- split.", ""] {
    if line == "" {
      ignore(state.blank_line())
      continue
    }
    let stream = @mode.StringStream::new(line, tab_size=4)
    while !stream.eol() {
      ignore(state.token(stream))
      stream.start = stream.pos
    }
  }
  assert_eq(state.indent("", ""), Some(6))
  assert_eq(state.copy().indent("-", "-"), Some(4))
  assert_eq(state.indent("Qed.", "Qed."), Some(0))
}
