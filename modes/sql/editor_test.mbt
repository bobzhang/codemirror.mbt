///|
test "custom SQL dictionaries, copied comment state and a parent token start" {
  let spec = @mode.ModeSpec::new("sql", options={
    "keywords": Json::object({ "prefixword": Json::boolean(true) }),
    "atoms": Json::object({ "both": Json::boolean(true) }),
    "builtin": Json::object({ "both": Json::boolean(true) }),
  })
  let state = @mode.start_state(@mode.get_mode(@mode.ModeConfig::new(), spec))
  assert_eq(state.token(@mode.StringStream::new("both")), Some("atom"))
  let stream = @mode.StringStream::new("prefixword")
  stream.pos = 6
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 10)
  ignore(state.token(@mode.StringStream::new("/*")))
  let copy = state.copy()
  assert_eq(copy.token(@mode.StringStream::new("*/")), Some("comment"))
  assert_eq(copy.token(@mode.StringStream::new("both")), Some("atom"))
  assert_eq(state.token(@mode.StringStream::new("both")), Some("comment"))
}

///|
test "SQL takes a snapshot of caller-owned MoonBit dictionaries" {
  let keys = Map([("old", Json::boolean(true))])
  let spec = @mode.ModeSpec::new("sql", options={
    "keywords": Json::object(keys),
  })
  let m = @sql.sql_mode(@mode.ModeConfig::new(), spec)
  let s = @mode.start_state(m)
  keys["added"] = Json::boolean(true)
  assert_eq(s.token(@mode.StringStream::new("old")), Some("keyword"))
  assert_eq(s.token(@mode.StringStream::new("added")), None)
}
