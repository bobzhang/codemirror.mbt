///|
fn tokens(s : @ttcn_cfg.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "TTCN configuration sections, masks, commands, and punctuation" {
  let s = @ttcn_cfg.State::new()
  assert_eq(tokens(s, "[LOGGING]"), [("[LOGGING]", Some("number sectionTitle"))])
  assert_eq(tokens(s, "FileMask:=TTCN_ERROR || Yes"), [
    ("FileMask", Some("keyword")),
    (":", Some("punctuation")),
    ("=", Some("punctuation")),
    ("TTCN_ERROR", Some("negative fileNCtrlMaskOptions")),
    (" ", None),
    ("||", Some("operator")),
    (" ", None),
    ("Yes", Some("keyword")),
  ])
  assert_eq(tokens(s, "BeginControlPart #run"), [
    ("BeginControlPart", Some("negative externalCommands")),
    (" ", None),
    ("#run", Some("comment")),
  ])
  assert_eq(tokens(s, "[A]b]]"), [("[A]b]]", Some("number sectionTitle"))])
}

///|
test "configuration quoted continuations and bit-string suffixes" {
  let s = @ttcn_cfg.State::new()
  assert_eq(tokens(s, "\"open"), [("\"open", Some("string"))])
  assert_eq(tokens(s, " tail\"o"), [(" ", None), ("tail\"o", Some("string"))])
  assert_eq(tokens(s, "'101'B 0xff.1"), [
    ("'101'B", Some("string")),
    (" ", None),
    ("0xff.1", Some("number")),
  ])
  assert_eq(tokens(s, "a😀9"), [
    ("a", Some("variable")),
    ("😀", Some("variable")),
    ("9", Some("variable")),
  ])
  assert_eq(@ttcn_cfg.tokenize("x\r\n").length(), 2)
}
