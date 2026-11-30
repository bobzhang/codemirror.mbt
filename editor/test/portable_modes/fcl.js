ADDON_UPSTREAM.push('mode/fcl/fcl.js')
ADDON_CASES.runmode_fcl = async () => {
  const response = await fetch("/.repos/codemirror5/mode/fcl/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({indentUnit: 3}, "text/x-fcl"), state = CodeMirror.startState(mode, 4)
  const out = [mode.name, mode.lineComment, mode.blockCommentStart, mode.blockCommentEnd,
    mode.fold, mode.electricChars]
  function scan(line, st, start = 0, pos = start, hidden = 0) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = start
    stream.pos = pos
    stream.hideFirstChars(hidden, () => {
      do {
        const before = stream.pos, style = mode.token(stream, st)
        out.push([stream.start, stream.pos, style])
        if (before < line.length && stream.pos <= before) throw new Error("FCL did not advance")
        stream.start = stream.pos
      } while (!stream.eol())
    })
    out.push(["end_var", "END_VAR", "x"].map(t => mode.indent(st, t)))
  }
  scan("xx\tFUZZIFY", state, 2, 2, 2)
  const copy = CodeMirror.copyState(mode, state)
  scan("       name", copy, 7, 7)
  out.push(mode.indent(state, "x"))
  scan("(* open", state)
  scan(" still open", state)
  scan(" */ RULE", state)
  scan(" END_FUZZIFY", copy)
  scan("xif", state, 1, 2)
  scan("Krule", state, 0, 1)
  scan("rule", state, 0, 8)
  return JSON.stringify([out, runModeTranscript("text/x-fcl", doc.querySelector("#code").value +
    "\r\nFUNCTION_BLOCK demo\n\tVAR_INPUT x\n004 07 0xFF 1e- .9E+2 :==\n" +
    "(* a */ term $𠮷 {😀 rule\r// a\n(/ also a comment\nEND_FUNCTION_BLOCK")])
}
