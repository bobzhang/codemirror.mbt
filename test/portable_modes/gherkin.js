ADDON_UPSTREAM.push("mode/gherkin/gherkin.js")
ADDON_CASES.runmode_gherkin = async () => {
  const response = await fetch("/.repos/codemirror5/mode/gherkin/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "text/x-feature"), state = CodeMirror.startState(mode)
  const stream = new CodeMirror.StringStream("😀功能: example")
  stream.start = stream.pos = 2
  const style = stream.hideFirstChars(2, () => mode.token(stream, state))
  const copy = CodeMirror.copyState(mode, state)
  CodeMirror.defineMode("gherkin-delimiter-test", config => CodeMirror.multiplexingMode(
    CodeMirror.getMode(config, "gherkin"), {open: "<", close: /@./, mode: CodeMirror.getMode(config, "text/plain")}))
  return JSON.stringify([stream.pos, style, mode.token(new CodeMirror.StringStream("Examples:"), copy),
    mode.token(new CodeMirror.StringStream("| name |"), state),
    runModeTranscript("gherkin-delimiter-test", 'Feature:\nExamples:\n"""\n<@😀"""\n# still quoted'),
    runModeTranscript("text/x-feature", doc.querySelector("#code").value +
      '\r\n功能: пример\nScenario Outline: <𠮷>\nGiven x\n"""\na\u2028b\n"""\nExamples:\n| tête |\n\n| 😀 |\n@タグ # note')])
}
