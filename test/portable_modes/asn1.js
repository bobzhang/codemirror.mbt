ADDON_UPSTREAM.push('mode/asn.1/asn.1.js')
ADDON_CASES.runmode_asn1 = async () => {
  const response=await fetch('/.repos/codemirror5/mode/asn.1/index.html')
  const html=new DOMParser().parseFromString(await response.text(),'text/html')
  const source=[
    "MODULE DEFINITIONS ::= BEGIN", "GET OPTIONAL current APPLICATION INTEGER ATTRIBUTE read-only",
    "Integer integer --comment", "a--b -- x", "1.2.3_foo |^^ 𠮷text", "{[ a; b := (x) ]}",
    "'101'B 'ABC'h '00'O 'AA'Z", "'first", "", "  next' end", "\"escaped\\", "x\"",
    "hasOwnProperty toString constructor", "END",
  ].join('\r\n')
  const out=[runModeTranscript('text/x-ttcn-asn',html.querySelector('#ttcn-asn-code').value)]
  for(const spec of ['text/x-ttcn-asn','asn.1',{name:'asn.1',keywords:{X:false,SHARED:0},storage:{Y:true,SHARED:true},multiLineStrings:true}]) {
    out.push(runModeTranscript(spec,source+"\nX Y SHARED"))
  }
  const m=CodeMirror.getMode({indentUnit:2},'text/x-ttcn-asn'), st=CodeMirror.startState(m,5)
  out.push([m.name,m.lineComment,m.electricChars,m.fold])
  function scan(line,state,hidden=0,pos=hidden,start=pos,once=false){
    const s=new CodeMirror.StringStream(line,4);s.start=start;s.pos=pos
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos,style=m.token(s,state);out.push([s.start,s.pos,style])
      if(once||s.eol())break
      if(s.pos<=before)throw Error('ASN.1 did not advance')
      s.start=s.pos
    }while(!s.eol())})
  }
  scan('xx"open string',st,2)
  const copy=CodeMirror.copyState(m,st)
  scan('xx end"H BEGIN',st,2);scan('xx still open',copy,2);scan('xx"',copy,2)
  scan('INTEGER',st,0,2,0,true);scan('😀xxx',st,0,1,1,true);scan('END',st,0,5,0,true)
  return JSON.stringify(out)
}
