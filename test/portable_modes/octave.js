ADDON_UPSTREAM.push("mode/octave/octave.js")
ADDON_CASES.runmode_octave = async () => {
  const response = await fetch("/.repos/codemirror5/mode/octave/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({indentUnit: 4}, "text/x-octave")
  const state = CodeMirror.startState(mode)
  const out = []
  function scan(text, target) {
    const s = new CodeMirror.StringStream(text)
    while (!s.eol()) {
      s.start = s.pos
      out.push([s.start, mode.token(s, target), s.pos])
    }
  }
  scan("%{", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("%} one %} 2'", copy)
  scan("still a comment 😀", state)
  out.push(runModeTranscript("text/x-octave", doc.querySelector("#code").value +
    "\r\nif𠮷' sin(0xFj +.5D-2i)' 'a''b'\n%{\na\u2028%}\na %} 😀 %} 2\n"))
  return JSON.stringify(out)
}
