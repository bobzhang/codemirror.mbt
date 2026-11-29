ADDON_UPSTREAM.push("mode/solr/solr.js")
ADDON_CASES.runmode_solr = async () => {
  const response = await fetch("/.repos/codemirror5/mode/solr/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({}, "text/x-solr")
  const state = CodeMirror.startState(mode)
  function read(state, line, pos = 0) {
    const stream = new CodeMirror.StringStream(line)
    stream.pos = pos
    const out = []
    while (!stream.eol()) {
      stream.start = stream.pos
      out.push([mode.token(stream, state), stream.pos])
      if (stream.pos <= stream.start) throw Error("Solr did not advance")
    }
    return out
  }
  const temporaryEnd = new CodeMirror.StringStream("")
  const atEnd = [mode.token(temporaryEnd, state), temporaryEnd.pos]
  const start = read(state, '"continued\\')
  const branch = CodeMirror.copyState(mode, state)
  return JSON.stringify([
    runModeTranscript("text/x-solr", doc.querySelector("textarea").value),
    runModeTranscript("solr", 'id:😀AND (^2 && a|b) "hey\\\r\n  😀\\\"" OR NaN 0.000001 1.0'),
    atEnd, start, read(branch,' branch\\'), read(state,'end" AND x'), read(branch,' \\"end"'),
    read(state,"😀AND:x",1), read(state,"f:x",-1),
  ])
}
