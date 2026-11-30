ADDON_UPSTREAM.push("mode/ttcn/ttcn.js")
ADDON_CASES.runmode_ttcn = async () => {
  const response=await fetch("/.repos/codemirror5/mode/ttcn/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-ttcn",doc.querySelector("textarea").value)]
  function scan(mode,state,line,start=0,pos=start) {
    const stream=new CodeMirror.StringStream(line,4)
    stream.start=start; stream.pos=pos
    while(!stream.eol()) {
      const prev=stream.pos, style=mode.token(stream,state)
      out.push([stream.current(),style,stream.pos])
      if(stream.pos<=prev) throw Error("TTCN did not advance")
      stream.start=stream.pos
    }
  }
  for(const name of ["text/x-ttcn3","text/x-ttcnpp"]) {
    const m=CodeMirror.getMode({},name),s=CodeMirror.startState(m)
    scan(m,s,"module x { %MACRO @lazy true '10'B 😀 }")
    scan(m,s,"/*")
    const copy=CodeMirror.copyState(m,s)
    scan(m,copy,"close */ int2hex")
    scan(m,s,"still comment")
  }
  const custom=CodeMirror.getMode({},{name:"ttcn",keywords:{both:false,prefixword:true},types:{both:true}})
  const state=CodeMirror.startState(custom)
  scan(custom,state,"prefixword",0,6)
  scan(custom,state,'both "open')
  scan(custom,state,"both")
  return JSON.stringify(out)
}
