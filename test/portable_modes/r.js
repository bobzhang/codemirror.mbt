ADDON_UPSTREAM.push("mode/r/r.js")
ADDON_CASES.runmode_r = async root => {
  const response=await fetch("/.repos/codemirror5/mode/r/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-rsrc",doc.querySelector("#code").value)]
  const source=["if (ok) f(=1) else if (a) {","\tNA_real_ <- list(.2e2, 1e2, 22e-3L,0xA,0X1, .x1, ...)",
    '  `quoted var` %in% value$part', '  x = "😀\\x32\\u1234\\U00009F87\\u{ff}\\0344', '  close"', '}'].join("\r\n")
  out.push(runModeTranscript("r",source))
  const cm=CodeMirror(root,{value:source,mode:"r"}), word=cm.getHelper(CodeMirror.Pos(0,0),"wordChars")
  out.push([cm.getHelper(CodeMirror.Pos(0,0),"hintWords"),["a",".","!","_","é"].map(c=>word.test(c))])
  const mode=CodeMirror.getMode({indentUnit:3},"r"), st=CodeMirror.startState(mode)
  function scan(line,state,pos=0,start=pos,hidden=0,once=false) {
    const s=new CodeMirror.StringStream(line,4)
    s.pos=pos;s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=mode.token(s,state)
      out.push([s.start,s.pos,style,...["x","{","}",")","]"].map(t=>mode.indent(state,t))])
      if(once||s.eol())break
      if(s.pos<=before)throw Error("R tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan("xxif (a)",st,2,2,2)
  scan("xx\tf(",st,2,2,2)
  const copy=CodeMirror.copyState(mode,st)
  scan('xx\t = "open',st,2,2,2)
  scan('xx\targ=1)',copy,2,2,2)
  scan('xx\t\\u{abc} end")',st,2,2,2)
  scan("xreturn",st,3,1,0,true)
  scan('😀a',st,1,1,0,true)
  scan("'open",st)
  scan("x",st,8,0,0,true)
  return JSON.stringify(out)
}
