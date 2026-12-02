// The portable key-name normalization against upstream's regexps.

///|
fn normalize_with_regexps(name : String) -> String? {
  let parts = @js.RegExp::new("-(?!$)").split(name)
  let mods = parts[:parts.length() - 1]
  let flags = [false, false, false, false]
  for m in mods {
    if @js.RegExp::new("^(cmd|meta|m)$", flags="i").matches(m) {
      flags[0] = true
    } else if @js.RegExp::new("^a(lt)?$", flags="i").matches(m) {
      flags[1] = true
    } else if @js.RegExp::new("^(c|ctrl|control)$", flags="i").matches(m) {
      flags[2] = true
    } else if @js.RegExp::new("^s(hift)?$", flags="i").matches(m) {
      flags[3] = true
    } else {
      return None
    }
  }
  let mut name = parts[parts.length() - 1]
  if flags[1] {
    name = "Alt-" + name
  }
  if flags[2] {
    name = "Ctrl-" + name
  }
  if flags[0] {
    name = "Cmd-" + name
  }
  if flags[3] {
    name = "Shift-" + name
  }
  Some(name)
}

///|
test "key names normalize as with upstream's regexps" {
  let names = [
    "a", "-", "Ctrl--", "Ctrl-A", "shift-ctrl-a", "S-C-M-A-x", "Cmd-Alt-Shift-Ctrl-Up",
    "META-control-ALT-SHIFT-F1", "c-s-'('", "Alt--", "m-a", "Ctrl-Shift--", "Shift-Space",
    "Mod-Enter", "a-b-c-d",
  ]
  for n in names {
    let expected = normalize_with_regexps(n)
    match expected {
      Some(e) => assert_eq(normalize_key_name(n), e, msg=n)
      None => ()
    }
  }
  assert_eq(split_key_name("a--b"), ["a", "", "b"])
  assert_eq(split_key_name("Ctrl--"), ["Ctrl", "-"])
  assert_eq(split_key_name("-"), ["-"])
}

///|
test "panic an unknown modifier name is rejected" {
  ignore(normalize_key_name("Mod-Enter"))
}

///|
test "panic a non-modifier before the key is rejected" {
  ignore(normalize_key_name("a-b-c-d"))
}
