ADDON_UPSTREAM.push('mode/vb/vb.js')
ADDON_CASES.runmode_vb = async root => {
  const response=await fetch('/.repos/codemirror5/mode/vb/index.html')
  const doc=new DOMParser().parseFromString(await response.text(),'text/html')
  const lines=[
    'Module Example', ' Sub Main()', '  Do While n < 2', '\tIf x Then',
    '  End If', ' Loop', ' End Sub', 'End Module',
    '#region Global', 'x.Foo .If .not &H1F &O70 0x 0 12.F 12.f .3fJ 12FjL',
    'a//= x << 1 >> 2 .😀 [({ })]', '"a\'b" variable', "' comment",
  ]
  const out=[runModeTranscript('text/x-vb',doc.querySelector('textarea').value),
    runModeTranscript('vb',lines.join('\r\n')),
    runModeTranscript({name:'vb',singleLineStringErrors:true},'"open\nclose" If')]
  const m=CodeMirror.getMode({indentUnit:3},'vb')
  const cm=CodeMirror(root,{mode:"vb",value:"Module Demo"})
  out.push([m.lineComment,m.electricChars,cm.getHelper(CodeMirror.Pos(0,0),"hintWords")])
  function scan(st,line,pos=0,start=pos,hidden=0){
    const s=new CodeMirror.StringStream(line,4); s.pos=pos;s.start=start
    s.hideFirstChars(hidden,()=>{while(!s.eol()){
      const before=s.pos,k=m.token(s,st)
      out.push([s.start,s.pos,k??null,...['',' End If','Else','next','\tcase 1'].map(t=>m.indent(st,t))])
      if(s.pos<=before)throw Error('VB failed to advance')
      s.start=s.pos
    }})
  }
  const st=CodeMirror.startState(m);scan(st,'xxDo While',2,2,2)
  const fork=CodeMirror.copyState(m,st)
  scan(st,'End If');scan(fork,'  Next');scan(st,'xx.Foo',2,2,2)
  scan(fork,'😀Object',1,1);scan(st,'x.If',2,1)
  return JSON.stringify(out)
}
