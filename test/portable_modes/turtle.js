ADDON_UPSTREAM.push('mode/turtle/turtle.js')
ADDON_CASES.runmode_turtle = async () => {
  const resp=await fetch('/.repos/codemirror5/mode/turtle/index.html')
  const doc=new DOMParser().parseFromString(await resp.text(),'text/html')
  const probe=['@BASE <a😀b> .','{ a: <x> { b: <y> } after: [',
    "a: 'open\\'", "\t😀' ; #tail", '] . }', '<=&& <\u00a0next @PrEfIx X', 'a A @PREFIX: 😀abc:'].join('\r\n')
  const out=[runModeTranscript('text/turtle',doc.querySelector('#code').value),runModeTranscript('turtle',probe)]
  const mode=CodeMirror.getMode({indentUnit:3},'text/turtle'), state=CodeMirror.startState(mode)
  function scan(st,line,pos=0,start=pos,hidden=0,once=false){
    const s=new CodeMirror.StringStream(line,4)
    s.start=start;s.pos=pos
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=mode.token(s,st)
      out.push([s.start,s.pos,style??null,...['x','}',']',')'].map(t=>mode.indent(st,t))])
      if(once||s.eol())break
      if(before>=s.pos)throw Error('Turtle made no progress')
      s.start=s.pos
    }while(!s.eol())})
  }
  scan(state,'xx\t{ a: <x> { b: <y> }',2,2,2)
  const fork=CodeMirror.copyState(mode,state)
  scan(state,'xx\t"x',2,2,2);scan(fork,'xx[ z:',2,2,2)
  scan(state,'xx\tcontinued" . }',2,2,2)
  scan(fork,'xx\t] }',2,2,2)
  for(const [line,start,pos] of [['x@base',1,3],['😀abc',1,1],['@prefix',0,9]])scan(CodeMirror.startState(mode),line,pos,start,0,true)
  return JSON.stringify(out)
}
