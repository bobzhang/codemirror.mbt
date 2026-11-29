ADDON_UPSTREAM.push("mode/clojure/clojure.js")
ADDON_CASES.runmode_clojure = async () => {
  const r = await fetch("/.repos/codemirror5/mode/clojure/index.html")
  const doc = new DOMParser().parseFromString(await r.text(), "text/html")
  const out = [runModeTranscript("text/x-clojure", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 3, tabSize: 4}, "application/edn")
  const state = CodeMirror.startState(mode)
  function scan(line, s) {
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, s)
      out.push([stream.start, stream.pos, style, s.lastToken])
    }
    out.push(mode.indent(s, ""))
  }
  scan("\t(defn f [𠮷] (comment (x)", state)
  const copy = CodeMirror.copyState(mode, state)
  scan(") :closed \"😀", copy)
  scan("still in comment) (/ 1/2 2rff -1.0e-2)", state)
  scan("finish\")", copy)
  out.push(runModeTranscript("text/x-clojurescript", "\\space \\o123 \\u03BB \\😀 /9 :😀/id 2' #x"))
  return JSON.stringify(out)
}
