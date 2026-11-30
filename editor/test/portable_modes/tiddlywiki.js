ADDON_UPSTREAM.push("mode/tiddlywiki/tiddlywiki.js")
ADDON_CASES.runmode_tiddlywiki = async () => {
  const response = await fetch("/.repos/codemirror5/mode/tiddlywiki/index.html")
  const doc = new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-tiddlywiki",doc.querySelector("textarea").value)]
  const mode=CodeMirror.getMode({}, "text/x-tiddlywiki")
  const s=CodeMirror.startState(mode)
  function scan(state,line,from=0) {
    const stream=new CodeMirror.StringStream(line,4)
    stream.lineStart=stream.pos=from
    while(!stream.eol()) {
      stream.start=stream.pos
      const style=mode.token(stream,state)
      out.push([stream.current(),style,stream.pos])
      if(stream.pos<=stream.start) throw Error("TiddlyWiki did not advance")
    }
  }
  scan(s,"<<list tags>> http://a.b?; [[😀]]")
  scan(s,"ab{{{",2)
  const copy=CodeMirror.copyState(mode,s)
  scan(copy,"}}}")
  scan(copy,"!header")
  scan(s,"still 😀")
  scan(s,"}}}")
  scan(s,"{{{open\u2028x}}}")
  scan(s,"/%comment")
  scan(s,"closing%/ ''bold''")
  return JSON.stringify(out)
}
