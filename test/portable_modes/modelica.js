ADDON_UPSTREAM.push('mode/modelica/modelica.js')
ADDON_CASES.runmode_modelica = async place => {
  const response = await fetch("/.repos/codemirror5/mode/modelica/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mime = "text/x-modelica"
  const cm = CodeMirror(place, {mode: mime})
  const m = CodeMirror.getMode({indentUnit: 3}, mime)
  const state = CodeMirror.startState(m)
  const out = [m.name, m.lineComment, m.blockCommentStart, m.blockCommentEnd,
    m.helperType, cm.getHelper(CodeMirror.Pos(0, 0), "hintWords")]
  function scan(line, st, hidden = 0, pos = hidden) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = hidden
    stream.pos = pos
    stream.hideFirstChars(hidden, () => {
      do {
        const before = stream.pos
        const style = m.token(stream, st)
        out.push([stream.start, stream.pos, style])
        if (before < line.length && stream.pos <= before) throw new Error("Modelica made no progress")
        stream.start = stream.pos
      } while (!stream.eol())
    })
    for (const text of ["x", "initial algorithm", "weekend"]) {
      const col = m.indent(st, text)
      out.push(col === CodeMirror.Pass ? "Pass" : col)
    }
  }
  scan(">> model X", state, 2)
  scan("  when b", state)
  scan("/*", state)
  const copy = CodeMirror.copyState(m, state)
  scan("*/ end when;", state)
  scan("  still in comment", copy)
  scan(' */ "note', copy)
  scan('next line" end', copy)
  scan("xend", state, 1, 2)
  scan("Real", state, 0, 8)
  const custom = {name: "modelica", keywords: {K: false, both: 0}, builtin: {B: true, both: true}, atoms: {A: null}}
  return JSON.stringify([runModeTranscript(mime, doc.querySelector("#modelica").value),
    runModeTranscript(mime, "model 名😀\r\nReal x:=1e+; // ok\n'q name' '' 'open\n1. .+ .- ./ .^ <="),
    runModeTranscript("modelica", "Real sin model true"),
    runModeTranscript(custom, "K B A both sin model"), out])
}
