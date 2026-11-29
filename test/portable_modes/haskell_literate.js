ADDON_UPSTREAM.push("mode/haskell/haskell.js", "mode/haskell-literate/haskell-literate.js")
ADDON_CASES.runmode_haskell_literate = async () => {
  const response=await fetch("/.repos/codemirror5/mode/haskell-literate/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-literate-haskell",doc.querySelector("#code").value)]
  const source=[
    "prose😀", " > not code", ">data A𠮷 = A", ">", ">{- comment", "still prose -}", ">{- inner -}-} where",
    '>s = "string\\', 'anything', '>\\gap"', ">>=> alias", "\\begin{code}", "main", "\\end{code}",
  ].join("\r\n")
  for(const spec of ["haskell-literate",{name:"haskell-literate",base:{name:"haskell",overrideKeywords:{alias:"atom"}}},
    {name:"haskell-literate",base:"text/plain"}]) {
    out.push(runModeTranscript(spec,source))
  }
  const m=CodeMirror.getMode({},"text/x-literate-haskell"), state=CodeMirror.startState(m)
  function scan(line,st,pos=0,start=pos,hidden=0,once=false) {
    const s=new CodeMirror.StringStream(line,4)
    s.pos=pos; s.start=start
    s.hideFirstChars(hidden,()=>{do {
      const before=s.pos, style=m.token(s,st)
      out.push([s.start,s.pos,style,CodeMirror.innerMode(m,st).mode.name])
      if(once||s.eol())break
      if(s.pos<=before)throw Error("Literate Haskell tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan("xx>{- open",state,2,1,2)
  const copy=CodeMirror.copyState(m,state)
  scan("prose -}",copy)
  scan("xx> -} where",state,2,2,2)
  scan(">already closed",copy)
  scan(">😀where",state,2,1,0,true)
  scan("prose",state)
  scan("prose",state,10,0,0,true)
  return JSON.stringify(out)
}
