///|
test "custom TTCN configuration fields use their original priority and parent token start" {
  let spec = @mode.ModeSpec::new("ttcn-cfg", options={
    "fileNCtrlMaskOptions": Json::object({
      "both": Json::boolean(false),
      "prefixword": Json::boolean(true),
    }),
    "externalCommands": Json::object({ "both": Json::boolean(true) }),
  })
  let mode = @mode.get_mode(@mode.ModeConfig::new(), spec)
  let state = @mode.start_state(mode)
  assert_eq(
    state.token(@mode.StringStream::new("both")),
    Some("negative fileNCtrlMaskOptions"),
  )
  let stream = @mode.StringStream::new("prefixword")
  stream.pos = 6
  assert_eq(state.token(stream), Some("negative fileNCtrlMaskOptions"))
  assert_eq(stream.pos, 10)
  ignore(state.token(@mode.StringStream::new("\"open\\")))
  let copy = state.copy()
  assert_eq(copy.token(@mode.StringStream::new("end\"")), Some("string"))
  assert_eq(
    copy.token(@mode.StringStream::new("both")),
    Some("negative fileNCtrlMaskOptions"),
  )
  assert_eq(state.token(@mode.StringStream::new("still open")), Some("string"))
}
