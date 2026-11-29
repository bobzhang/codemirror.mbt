ADDON_UPSTREAM.push('mode/dtd/dtd.js')
ADDON_CASES.runmode_dtd = async () => {
  const response = await fetch("/.repos/codemirror5/mode/dtd/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mime = "application/xml-dtd", mode = CodeMirror.getMode({indentUnit: 3}, mime)
  const state = CodeMirror.startState(mode, 2)
  const out = [mode.name, mode.electricChars]
  function scan(line, st, pos = 0, start = pos) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.pos = pos
    stream.start = start
    while (!stream.eol()) {
      const before = stream.pos, style = mode.token(stream, st)
      if (stream.pos <= before) throw new Error("DTD did not advance")
      out.push([stream.start, stream.pos, style])
      stream.start = stream.pos
    }
    indent(st)
  }
  function indent(st) {
    out.push(["x", "]", ">", "x>", "<x>"].map(t => mode.indent(st, t)))
  }
  scan("<!ELEMENT", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("[[", state)
  scan("ab", copy)
  indent(state)
  const independent = CodeMirror.startState(mode, 9)
  scan("]", independent)
  indent(copy)
  scan("<!", state)
  scan("<?xml", state)
  scan("str?>[", state)
  scan("😀?x", state, 1, 1)
  scan("short+", state, 2, 6)
  return JSON.stringify([out, runModeTranscript(mime, doc.querySelector("#code").value),
    runModeTranscript(mime, ["<!DOCTYPE test [", "<!ELEMENT node (abc+|#PCDATA)>", "<!---->",
    "  -->", "<?broken", 'next?> <!ENTITY e "😀', 'x\\"y">', "]>", "😀ab+ &q?"].join("\r\n"))])
}
