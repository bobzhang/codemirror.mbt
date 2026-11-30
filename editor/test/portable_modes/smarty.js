ADDON_UPSTREAM.push("mode/smarty/smarty.js")
ADDON_CASES.runmode_smarty = async () => {
  const response=await fetch("/.repos/codemirror5/mode/smarty/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-smarty",doc.querySelector("textarea").value)]
  function scan(m,s,line) {
    const stream=new CodeMirror.StringStream(line,4)
    while(!stream.eol()) {
      stream.start=stream.pos
      const style=m.token(stream,s)
      out.push([stream.current(),style,stream.pos])
      if(stream.pos<=stream.start) throw Error("Smarty did not advance")
    }
  }
  const m=CodeMirror.getMode({indentUnit:4},{name:"smarty",baseMode:"javascript",version:3})
  const s=CodeMirror.startState(m)
  scan(m,s,'let x = "open{$x.foo|escape}again";')
  scan(m,s,"a { x: 2 } {include file='x'}")
  scan(m,s,"{*open")
  const branch=CodeMirror.copyState(m,s)
  scan(m,branch,"done*} const z = 2;")
  scan(m,s,"still open")
  const custom=CodeMirror.getMode({},{name:"smarty",leftDelimiter:"[[",rightDelimiter:"]]"})
  scan(custom,CodeMirror.startState(custom),"😀[[$x@attr]] ok")
  const empty=CodeMirror.getMode({},{name:"smarty",leftDelimiter:"",rightDelimiter:""})
  scan(empty,CodeMirror.startState(empty),"a{$x}b")
  return JSON.stringify(out)
}
