ADDON_UPSTREAM.push('addon/mode/simple.js','mode/dockerfile/dockerfile.js')
ADDON_CASES.runmode_dockerfile=async()=>{
  const source=await (await fetch('/.repos/codemirror5/mode/dockerfile/index.html')).text()
  const demo=new DOMParser().parseFromString(source,'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({indentUnit:3},'text/x-dockerfile')
  const state=CodeMirror.startState(mode)
  function tokens(st,line,lineStart=0){
    const stream=new CodeMirror.StringStream(line,4),out=[]
    stream.pos=stream.start=stream.lineStart=lineStart
    let same=0
    while(!stream.eol()){
      stream.start=stream.pos
      const style=mode.token(stream,st)
      out.push([stream.pos,style,st.state,(st.stack||[]).slice(),st.indent||null])
      if (stream.pos===stream.start){if(++same>6)throw Error('Dockerfile stalled')}else same=0
    }
    return out
  }
  const cases=['   # comment','FROM#no args','FROM alpine ASbase','RUn #no args','SHELL  ["x",',
    '"😀"]','EXPOSE 80/udp 8080','ARG echo "a\\"b" suffix','CMD echo \\',
    '#continued','and x', 'RUN printf \'start \\', '😀\' end','RUN bad#tail','FROMAGE x','\u00a0CMD [a]','#x\u2028y']
  const rows=cases.map(row=>tokens(state,row))
  rows.push(tokens(state,'prefix\tCMD ["tab"]',6))
  return JSON.stringify([rows,runModeTranscript('text/x-dockerfile',demo)])
}
