ADDON_UPSTREAM.push("mode/ttcn-cfg/ttcn-cfg.js")
ADDON_CASES["runmode_ttcn-cfg"] = async () => {
  const response=await fetch("/.repos/codemirror5/mode/ttcn-cfg/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-ttcn-cfg",doc.querySelector("textarea").value)]
  function scan(mode,state,line,start=0,pos=start) {
    const stream=new CodeMirror.StringStream(line,4)
    stream.start=start; stream.pos=pos
    while(!stream.eol()) {
      const prev=stream.pos, style=mode.token(stream,state)
      out.push([stream.current(),style,stream.pos])
      if(stream.pos<=prev) throw Error("TTCN configuration did not advance")
      stream.start=stream.pos
    }
  }
  const m=CodeMirror.getMode({},"text/x-ttcn-cfg"),s=CodeMirror.startState(m)
  scan(m,s,"[LOGGING]")
  scan(m,s,"FileMask:=TTCN_ERROR || TTCN_WARNING")
  scan(m,s,'LogFile := "open')
  const copy=CodeMirror.copyState(m,s)
  scan(m,copy,'close"H Yes')
  scan(m,s,"still open 😀")
  const custom=CodeMirror.getMode({},{name:"ttcn-cfg",fileNCtrlMaskOptions:{both:false,prefixword:true},externalCommands:{both:true}})
  const c=CodeMirror.startState(custom)
  scan(custom,c,"prefixword",0,6)
  scan(custom,c,"both")
  return JSON.stringify(out)
}
