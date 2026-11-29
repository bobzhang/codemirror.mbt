ADDON_UPSTREAM.push("mode/pegjs/pegjs.js")
ADDON_CASES.runmode_pegjs = async () => {
  const response=await fetch("/.repos/codemirror5/mode/pegjs/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("pegjs",doc.querySelector("textarea").value)]
  const m=CodeMirror.getMode({indentUnit:4},"pegjs"),s=CodeMirror.startState(m)
  function scan(state,line) {
    const stream=new CodeMirror.StringStream(line,4)
    let retries=0
    while(!stream.eol()) {
      stream.start=stream.pos
      const style=m.token(stream,state)
      out.push([stream.pos,stream.current(),style])
      retries=stream.pos===stream.start ? retries+1 : 0
      if(retries>1) throw Error("PEG.js did not advance")
    }
  }
  scan(s,'f = [] / [a\\]b] / "😀"')
  scan(s,"rule = x:part { let v = 2;")
  const branch=CodeMirror.copyState(m,s)
  scan(branch,"return {p: v}; } thenRule")
  scan(s,"return /[xy]/gi.test(v); } next")
  scan(s,"/* commented")
  const copy=CodeMirror.copyState(m,s)
  scan(copy,"close */ label:rule")
  scan(s,"still a comment")
  const original = CodeMirror.modes.javascript
  try {
    CodeMirror.defineMode("javascript", () => ({
      token(stream) {
        if (stream.eat("{")) {
          stream.start = stream.pos
          stream.eatSpace()
          return null
        }
        stream.skipToEnd()
        return "child"
      }
    }))
    out.push(runModeTranscript("pegjs", "{ rule"))
  } finally {
    CodeMirror.defineMode("javascript", original)
  }
  return JSON.stringify(out)
}
