ADDON_UPSTREAM.push("mode/cypher/cypher.js")
ADDON_CASES.runmode_cypher = async () => {
  const response = await fetch("/.repos/codemirror5/mode/cypher/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({indentUnit: 2}, "application/x-cypher-query")
  const state = CodeMirror.startState(mode), indents = []
  for (const line of ["\t[", "  n:Person", "  .foo", "]"]) {
    indents.push(mode.indent(state, line.trimStart()))
    const s = new CodeMirror.StringStream(line, 4)
    while (!s.eol()) { s.start = s.pos; mode.token(s, state) }
    const copy = CodeMirror.copyState(mode, state)
    indents.push(mode.indent(copy, "]"), mode.indent(state, ""))
  }
  CodeMirror.defineMode("cypher-delimiter-test", config => CodeMirror.multiplexingMode(
    CodeMirror.getMode(config, "text/plain"), {open: /@./, close: ";", mode: CodeMirror.getMode(config, "cypher")}))
  return JSON.stringify([indents, runModeTranscript("cypher-delimiter-test", "@😀MATCH;"), runModeTranscript("application/x-cypher-query",
    doc.querySelector("#code").value + "\r\nRETURN 'unclosed\n(n:node-1) 😀x 12 //𠮷")])
}
