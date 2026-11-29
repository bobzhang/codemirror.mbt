ADDON_UPSTREAM.push('mode/vbscript/vbscript.js','mode/smarty/smarty.js')
ADDON_CASES.runmode_vbscript = async root => {
  const doc=new DOMParser().parseFromString(await(await fetch('/.repos/codemirror5/mode/vbscript/index.html')).text(),'text/html')
  const samples=['On Error Resume Next', 'on error goto 0', 'option explicit',
    'Do While n <> 3', 'exit do', 'End If', 'x.end x.End .Write .WScript .Test',
    '1.3f &H1A &H13 &HFF .3J 0.1 1..2z', 'Response.Write Request.QueryString',
    'set x = "a\'b"', 'REM = "comment"', '😀# x']
  const out=[runModeTranscript('text/vbscript',doc.querySelector('textarea').value),
    runModeTranscript('vbscript',samples.join('\r\n')),
    runModeTranscript({name:'vbscript',singleLineStringErrors:true},'"open\nclose"')]
  {
    const cm=CodeMirror(root,{mode:'text/vbscript',indentUnit:3}); const m=cm.getMode()
    out.push([m.electricChars,m.lineComment])
    let state=CodeMirror.startState(m)
    function scan(text,pos=0,start=pos,hidden=0){
      const s=new CodeMirror.StringStream(text,4);s.pos=pos;s.start=start
      s.hideFirstChars(hidden,()=>{while(!s.eol()){
        let before=s.pos,k=m.token(s,state)
        out.push([s.start,s.pos,k??null,m.indent(state,''),m.indent(state,'   End If')])
        if(s.pos<=before)throw Error('VBScript failed to advance')
        s.start=s.pos
      }})
    }
    for(const line of samples)scan(line)
    scan('xxDo While',2,2,2)
    const copy=CodeMirror.copyState(m,state)
    scan('loop');state=copy;scan('Exit Do')
    scan('😀Object',1);scan('x.end',2,1)
  }
  // Smarty lends a shortened stream to the same VBScript scanner.
  out.push(runModeTranscript({name:'smarty',baseMode:'vbscript'},'12.12.12.x {$n} Response'))
  return JSON.stringify(out)
}
