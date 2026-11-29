ADDON_UPSTREAM.push('mode/groovy/groovy.js')
ADDON_CASES.runmode_groovy = async () => {
  const resp=await fetch('/.repos/codemirror5/mode/groovy/index.html')
  const doc=new DOMParser().parseFromString(await resp.text(),'text/html')
  const lines=['@Package.Name class Demo {','def value = "hello $a.b.+ tail"',
    'def multi = """start','  ${foo({a -> a})} $foo.bar.baz end"""',
    "'''single '", "other'''", 'return /a\\/b/', 'n = 1e+2', 'field: this.property', '}']
  const out=[runModeTranscript('text/x-groovy',doc.querySelector('textarea').value),
    runModeTranscript('groovy',lines.join('\r\n'))]
  const mode=CodeMirror.getMode({indentUnit:3},'text/x-groovy')
  const state=CodeMirror.startState(mode,2)
  function scan(s,line,pos=0,start=pos,hidden=0,once=false){
    const st=new CodeMirror.StringStream(line,4);st.start=start;st.pos=pos
    st.hideFirstChars(hidden,()=>{do{
      const before=st.pos,style=mode.token(st,s)
      out.push([st.start,st.pos,style??null,...['x','{','}',')'].map(after=>{
        const n=mode.indent(s,after);return n===CodeMirror.Pass?'Pass':n
      })])
      if(st.eol()||once)break
      if(st.pos<=before)throw Error('Groovy did not advance')
      st.start=st.pos
    }while(!st.eol())})
  }
  scan(state,'xx\t{ arg ->',2,2,2)
  scan(state,'xx"${{',2,2,2)
  const fork=CodeMirror.copyState(mode,state)
  scan(state,'xx} }"',2,2,2);scan(fork,'xx} tail"',2,2,2)
  for(const [line,pos,start] of [['xclass',3,1],['😀abc',1,1],['return',8,0]])scan(CodeMirror.startState(mode),line,pos,start,0,true)
  return JSON.stringify(out)
}
