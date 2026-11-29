ADDON_UPSTREAM.push('mode/haskell/haskell.js')
ADDON_CASES.runmode_haskell = async () => {
  const response=await fetch('/.repos/codemirror5/mode/haskell/index.html')
  const html=new DOMParser().parseFromString(await response.text(),'text/html')
  const source=[
    "module Data.Thing where", "data Tree a = Leaf a | Node (Tree a)",
    "n = 0xA9 + 0o77 - 4.2E-3 + 1e+ + 0x", "-- comment", "---> ! --!",
    "{-# SPECIALIZE {- nested -}", "  NOINLINE f #-} Just True",
    "x = \"gap\\", '\\end" ++ "bad', "id𠮷 = λ ++ map", "s = '😀' + '\\n' ..",
    "line\u2028break $! _ \u00a0", "toString constructor hasOwnProperty",
  ].join('\r\n')
  const out=[runModeTranscript('text/x-haskell',html.querySelector('#code').value)]
  for(const spec of ['text/x-haskell',{name:'haskell',overrideKeywords:{data:'custom',Thing:'annotation','-- comment':'note',' ':'space','λ':'symbol'}}]){
    out.push(runModeTranscript(spec,source))
  }
  const m=CodeMirror.getMode({indentUnit:3},'text/x-haskell'), st=CodeMirror.startState(m)
  out.push([m.name,m.lineComment,m.blockCommentStart,m.blockCommentEnd])
  function scan(line,state,hidden=0,pos=hidden,start=pos,once=false){
    const s=new CodeMirror.StringStream(line,4)
    s.pos=pos;s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=m.token(s,state);out.push([s.start,s.pos,style])
      if(once||s.eol())break
      if(s.pos<=before)throw Error('Haskell did not advance')
      s.start=s.pos
    }while(!s.eol())})
  }
  scan('xx{-# outer {- inner',st,2)
  const copy=CodeMirror.copyState(m,st)
  scan('xx-} -} Nothing',st,2)
  scan('xxstill inner -}',copy,2);scan('xx-} case',copy,2)
  scan('data',st,0,2,0,true);scan('𠮷abc',st,0,1,1,true)
  scan('let',st,0,4,0,true)
  return JSON.stringify(out)
}
