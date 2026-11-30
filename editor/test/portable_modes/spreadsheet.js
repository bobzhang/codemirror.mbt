ADDON_UPSTREAM.push("mode/spreadsheet/spreadsheet.js")
ADDON_CASES.runmode_spreadsheet = async () => {
  const response = await fetch("/.repos/codemirror5/mode/spreadsheet/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "text/x-spreadsheet"), state = CodeMirror.startState(mode)
  const stream = new CodeMirror.StringStream("😀[")
  stream.start = stream.pos = 2
  const open = mode.token(stream, state), copy = CodeMirror.copyState(mode, state)
  const close = new CodeMirror.StringStream("]")
  const callbacks = [mode.token(close, copy), close.pos, mode.token(close, copy), close.pos]
  return JSON.stringify([open, stream.pos, callbacks, mode.token(new CodeMirror.StringStream("A"), state),
    runModeTranscript("text/x-spreadsheet", doc.querySelector("#code").value +
      "\r\n[] [a\\]😀]\n'continued\n\n𠮷'\\abc$123x ; A.B(C2)")])
}
