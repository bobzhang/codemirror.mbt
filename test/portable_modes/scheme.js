ADDON_UPSTREAM.push("mode/scheme/scheme.js")
ADDON_CASES.runmode_scheme = async () => {
  const response = await fetch("/.repos/codemirror5/mode/scheme/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const mode = CodeMirror.getMode({tabSize: 4}, "text/x-scheme")
  const state = CodeMirror.startState(mode)
  const out = [runModeTranscript("text/x-scheme", doc.querySelector("#code").value)]
  function scan(line, s) {
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, s)
      out.push([stream.current(), style, stream.pos])
    }
    out.push(mode.indent(s, ""))
  }
  scan("\t(define (𠮷 x)", state)
  scan("'(a [b]) #;(ignore λ) #|open", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("in comment |# #x#e-ff+fi", copy)
  scan("still comment |# #e#b101/10)", state)
  out.push(runModeTranscript("text/x-scheme", "+i -2 2##.# 1/2 1-2i #d1@-2 \\o '#; ) |quoted symbol|"))

  const delegated = new CodeMirror.StringStream("ab(f x", 4)
  delegated.start = 0
  delegated.pos = 2
  const fresh = CodeMirror.startState(mode)
  out.push([mode.token(delegated, fresh), delegated.pos, mode.indent(fresh, "")])
  return JSON.stringify(out)
}
