ADDON_UPSTREAM.push("mode/stex/stex.js")
ADDON_CASES.runmode_stex = async () => {
  const response = await fetch("/.repos/codemirror5/mode/stex/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-latex", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 2}, "text/x-stex")
  const state = CodeMirror.startState(mode)
  function scan(m, s, line) {
    if (!line.length) m.blankLine(s)
    const stream = new CodeMirror.StringStream(line,4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = m.token(stream,s)
      out.push([stream.current(),style,stream.pos])
      if (stream.pos <= stream.start) throw Error("sTeX did not advance")
    }
  }
  scan(mode,state,"\\importmodule")
  const copy = CodeMirror.copyState(mode,state)
  scan(mode,copy,"[first]")
  scan(mode,state,"{second}")
  scan(mode,copy,"{third}")
  scan(mode,state,"\\documentclass[opt]{article} \\ref{{😀x}}")
  scan(mode,state,"$x_1+\\alpha$ % tail")
  scan(mode,state,"\\[ 12. + .25")
  scan(mode,state,"\\] $$x$$")
  const math = CodeMirror.getMode({}, {name: "stex", inMathMode: true})
  const fragment = CodeMirror.startState(math)
  scan(math,fragment,"x & 𠮷 \\%")
  scan(math,fragment,"")
  scan(math,fragment,"x")
  return JSON.stringify(out)
}
