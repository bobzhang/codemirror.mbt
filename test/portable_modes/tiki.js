ADDON_UPSTREAM.push("mode/tiki/tiki.js")
ADDON_CASES.runmode_tiki = async () => {
  const response = await fetch("/.repos/codemirror5/mode/tiki/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/tiki", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 2}, "text/tiki")
  const state = CodeMirror.startState(mode)
  function scan(s, line, from = 0) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.lineStart = stream.pos = from
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, s)
      out.push([stream.current(), style, stream.pos])
      if (stream.pos <= stream.start) throw Error("Tiki did not advance")
    }
    out.push(mode.indent(s, line))
  }
  scan(state, "ab!header", 2)
  scan(state, "{P arg=>one, y='two'}")
  scan(state, "__bold__ ((😀)) ~np~open")
  const other = CodeMirror.copyState(mode,state)
  scan(other, " close ~/np~__ok__")
  scan(state, "still waiting")
  scan(state, "~/np~")
  scan(state, "^box")
  scan(state, "over lines^ [page]")
  return JSON.stringify(out)
}
