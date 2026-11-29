ADDON_UPSTREAM.push('mode/swift/swift.js')
ADDON_CASES.runmode_swift = async () => {
  const response=await fetch('/.repos/codemirror5/mode/swift/index.html')
  const doc=new DOMParser().parseFromString(await response.text(),'text/html')
  const probes=['@main struct Foo {','  let `let` = 0x2.fp-3', '#if os(macOS)',
    '  func f(_ x: Int) -> String {', '    """first \\(value((1)))', '  😀 tail"""',
    '  } // end', '  /* open /* nested */ more', '*/ let x = .property + .$1',
    '} #endif', '`never closed .`quoted` ... ;..']
  const out=[runModeTranscript('text/x-swift',doc.querySelector('textarea').value),runModeTranscript('swift',probes.join('\r\n'))]
  const mode=CodeMirror.getMode({indentUnit:3},'swift'), state=CodeMirror.startState(mode)
  function scan(st,line,pos=0,start=pos,hidden=0,once=false) {
    const s=new CodeMirror.StringStream(line,4);s.pos=pos;s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=mode.token(s,st)
      out.push([s.start,s.pos,style??null,st.prev??null,st.indented,...['x','}',']',')'].map(t=>mode.indent(st,t))])
      if(s.eol()||once) break
      if(s.pos<=before)throw Error('Swift did not advance')
      s.start=s.pos
    }while(!s.eol())})
  }
  scan(state,'xx\tfunc f( ',2,2,2)
  scan(state,'xx"""a \\((',2,2,2)
  const copy=CodeMirror.copyState(mode,state)
  scan(state,'xx)1)"""',2,2,2);scan(copy,'xx)2)"""',2,2,2)
  for(const [line,start,pos] of [['xxlet',2,2],['!x{z',0,2],['😀@Ann',1,1],['none',0,6]])scan(CodeMirror.startState(mode),line,pos,start,0,true)
  return JSON.stringify(out)
}
