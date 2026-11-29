ADDON_UPSTREAM.push("mode/mbox/mbox.js")
ADDON_CASES.runmode_mbox = async place => {
  const response = await fetch("/.repos/codemirror5/mode/mbox/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const cm = CodeMirror(place, {mode: "application/mbox"})
  const mode = cm.getMode(), state = CodeMirror.startState(mode)
  const header = new CodeMirror.StringStream("😀To: <a>")
  header.start = header.pos = 2
  const atStart = header.hideFirstChars(2, () => mode.token(header, state))
  const copy = CodeMirror.copyState(mode, state)
  mode.blankLine(copy)
  const folded = new CodeMirror.StringStream(" <😀>")
  return JSON.stringify([cm.getHelper(CodeMirror.Pos(0, 0), "hintWords"),
    [atStart, header.pos, mode.token(folded, copy), folded.pos],
    runModeTranscript("application/mbox", doc.querySelector("#code").value +
      "\r\nFrom  a@b\u2028c\nX-Test:value\nSubject: 😀\n\t𠮷\n\nX-Test:body")])
}
