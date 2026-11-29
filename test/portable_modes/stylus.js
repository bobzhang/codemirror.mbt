ADDON_UPSTREAM.push("mode/stylus/stylus.js")
ADDON_CASES.runmode_stylus = async () => {
  const response = await fetch("/.repos/codemirror5/mode/stylus/index.html")
  const doc = new DOMParser().parseFromString(await response.text(),"text/html")
  const out = [runModeTranscript("text/x-styl",doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit:2},"text/x-styl")
  const state = CodeMirror.startState(mode)
  function scan(st,line) {
    const stream = new CodeMirror.StringStream(line,4)
    out.push(["indent",mode.indent(st,line.trimStart(),line)])
    let empty = 0
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream,st)
      out.push([stream.current(),style,stream.pos])
      empty = stream.pos === stream.start ? empty+1 : 0
      if (empty>4) throw Error("Stylus did not advance")
    }
  }
  for (const line of ["body","\t&:hover","\t\tcolor #abc","p"," background url(foo","a)","/* open"]) scan(state,line)
  const fork = CodeMirror.copyState(mode,state)
  scan(fork," close */ @media screen")
  scan(state," still comment */ mix(foo)")
  scan(state,".x { color: red !important } 😀")
  out.push([mode.fold,mode.lineComment,mode.blockCommentStart,mode.blockCommentEnd,mode.electricChars])
  return JSON.stringify(out)
}
