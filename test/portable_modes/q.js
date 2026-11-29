ADDON_UPSTREAM.push("mode/q/q.js")
ADDON_CASES.runmode_q = async () => {
  const response = await fetch("/.repos/codemirror5/mode/q/index.html")
  const doc = new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-q", doc.querySelector("textarea").value)]
  const mode=CodeMirror.getMode({indentUnit:4},"text/x-q")
  const state=CodeMirror.startState(mode)
  function scan(line,s) {
    const stream=new CodeMirror.StringStream(line,4)
    while(!stream.eol()) {
      stream.start=stream.pos
      const style=mode.token(stream,s)
      out.push([stream.current(),style,stream.pos])
    }
    out.push(mode.indent(s,"}"))
  }
  scan("select from t where x within (1;3)",state)
  scan("/ banner /   ",state)
  const copy=CodeMirror.copyState(mode,state)
  scan("\\",copy)
  scan("2001.02.03D12:34:56.12345 01b 1D15 ٠",copy)
  scan("still a comment 😀",state)
  scan("\\",state)
  scan("\\  ",state)
  scan("comment to EOF",state)
  return JSON.stringify(out)
}
