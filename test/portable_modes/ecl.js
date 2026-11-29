ADDON_UPSTREAM.push("mode/ecl/ecl.js")
ADDON_CASES.runmode_ecl = async () => {
  const response = await fetch("/.repos/codemirror5/mode/ecl/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({indentUnit: 2}, "text/x-ecl")
  const state = mode.startState(3), indents = []
  for (const line of ["IF (", "\t{", "STRING12 x;", "}", "/*", "close */)"]) {
    indents.push(mode.indent(state, line.trimStart()))
    const s = new CodeMirror.StringStream(line, 4)
    while (!s.eol()) {s.start=s.pos; mode.token(s,state)}
    indents.push(mode.indent(CodeMirror.copyState(mode,state), "}"))
  }
  return JSON.stringify([mode.electricChars, indents, runModeTranscript("text/x-ecl",
    doc.querySelector("textarea").value + "\r\n/*😀\n*/#define 𠮷\nIF(STRING_3, y);")])
}
