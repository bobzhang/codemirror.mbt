ADDON_UPSTREAM.push("mode/mirc/mirc.js")
ADDON_CASES.runmode_mirc = async () => {
  const response = await fetch("/.repos/codemirror5/mode/mirc/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const source = [
    'on ^*:JOIN:#: {', '  IF $ChAn == %room ECHO "welcome"', '$new.func:field  ( ;x ) ; remark',
    'for( inline;not-comment )', "%x😀,(x)", "1._ a{b} [x] \\😀set", '/* lead', '    x */ return',
    '; ( ( unparsed', '))missing;', ' ) ) ; say done', '$+ $: $$name Kick $!", "',
  ].join("\r\n")
  const out = [runModeTranscript("text/mirc", doc.querySelector("#code").value),runModeTranscript("mirc",source)]
  const mode = CodeMirror.getMode({}, "text/mirc")
  const state = CodeMirror.startState(mode)
  function scan(line,st,pos=0,start=pos,hidden=0,once=false) {
    const s = new CodeMirror.StringStream(line,4)
    s.pos=pos; s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos
      out.push([s.start,mode.token(s,st),s.pos])
      if(once||s.eol())break
      if(s.pos<=before)throw Error("mIRC tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan('xx; ( (',state,2,0,2)
  const copy = CodeMirror.copyState(mode,state)
  scan(') ) ;echo',state)
  scan('still inside',copy)
  scan(')) ;return',copy)
  scan('!ECHO',state,3,1,2,true)
  scan('😀set',state,1,1,0,true)
  scan('set',state,6,0,0,true)
  return JSON.stringify(out)
}
