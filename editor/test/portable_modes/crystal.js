ADDON_UPSTREAM.push('mode/crystal/crystal.js')
ADDON_CASES.runmode_crystal = async () => {
  const response = await fetch('/.repos/codemirror5/mode/crystal/index.html')
  const doc = new DOMParser().parseFromString(await response.text(),'text/html')
  const source = [
    'lib X', '  fun x : Int32', 'end', 'abstract def method?', 'macro def foo!',
    'value = "a#{x}b {{ y }} tail"', '%r(name) %q[a#{x}] %w!x y! %name',
    '@[Foo(1)] @@thing :[]= :name name!: 0xA_Ff 42_1.2e+2',
    "<<-'END'", '  literal #{x}', '  END after', '{% if true %}', '{% end %}', 'class !',
  ]
  const out = [
    runModeTranscript('text/x-crystal',doc.querySelector('textarea').value),
    runModeTranscript('crystal',source.join('\r\n')),
  ]
  const m=CodeMirror.getMode({indentUnit:3},'text/x-crystal')
  out.push([m.fold,m.lineComment,['xend','elsif','}',')','x','end!'].map(t=>m.electricInput.test(t))])
  function scan(st,text,pos=0,start=pos,hidden=0) {
    const s=new CodeMirror.StringStream(text,4);s.pos=pos;s.start=start
    let stalled=0
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=m.token(s,st)
      out.push([s.start,s.pos,style??null,...['x','}',')',' {% end %} ','end?','endX'].map(t=>m.indent(st,t))])
      if(s.eol())break
      if(before===s.pos){if(++stalled>4)throw Error('Crystal did not advance')}else stalled=0
      s.start=s.pos
    }while(!s.eol())})
  }
  const st=CodeMirror.startState(m)
  scan(st,'xx<<-TAG',2,2,2)
  const copy=CodeMirror.copyState(m,st)
  scan(st,'xx  TAG rest',2,2,2);scan(copy,'xx#{x} TAG',2,2,2)
  scan(copy,'xxTAG',2,2,2)
  scan(st,'class !');scan(st,'"{% if x %}"')
  for(const [l,p,a] of [['xif',2,1],['😀if',1,1],['x',8,0]])scan(CodeMirror.startState(m),l,p,a)
  return JSON.stringify(out)
}
