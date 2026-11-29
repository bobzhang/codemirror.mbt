ADDON_UPSTREAM.push('mode/asterisk/asterisk.js')
ADDON_CASES.runmode_asterisk = async () => {
  const response = await fetch("/.repos/codemirror5/mode/asterisk/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "text/x-asterisk"), state = CodeMirror.startState(mode)
  const out = [mode.name, mode.lineComment, mode.blockCommentStart, mode.blockCommentEnd]
  function one(line, pos, start, st) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = start
    stream.pos = pos
    const style = mode.token(stream, st)
    return [stream.pos, style]
  }
  out.push(one(";--", 0, 0, state))
  const copy = CodeMirror.copyState(mode, state)
  out.push(one("--;", 0, 0, state), one("--; after", 0, 0, copy),
    one("rules", 7, 0, state), one("xexten", 2, 1, state), one("=>", 0, 0, state))
  const sample = doc.querySelector("#code").value
  return JSON.stringify([out, runModeTranscript("text/x-asterisk", sample), runModeTranscript("text/x-asterisk", [
    "[missing", 'a "one" \'two\' ${}', "#include lib", "#exec script", "same bad", "include => other",
    "same => ,Answer()", "exten => ,1,Answer()", "exten => n,1,${ARG}", "same => n,😀Test",
    ";-- body", "  --; after", ";--- single", "exten => foo,1,MiXMonitor()",
    "😀word", "same => ", "id,Wait", "include => legacy,extension",
  ].join("\r\n"))])
}
