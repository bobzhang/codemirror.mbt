ADDON_UPSTREAM.push("mode/stylus/stylus.js")
ADDON_CASES.runmode_stylus = async place => {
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
  const editor = CodeMirror(place,{mode:"text/x-styl"})
  out.push(editor.getHelper(CodeMirror.Pos(0,0),"hintWords"))
  const nested = CodeMirror.startState(mode)
  for (const [line,start,pos] of [["    /*abc*/",0,4],["    /*abc*/",2,4],["p [div] div",2,3]]) {
    const stream = new CodeMirror.StringStream(line)
    stream.start=start
    stream.pos=pos
    out.push([mode.token(stream,nested),stream.current(),stream.pos])
  }
  return JSON.stringify(out)
}
