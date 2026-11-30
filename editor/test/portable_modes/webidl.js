ADDON_UPSTREAM.push("mode/webidl/webidl.js")
ADDON_CASES.runmode_webidl = async root => {
  const response=await fetch("/.repos/codemirror5/mode/webidl/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const source=[
    "interface-Demo : Error implements Base {", "typedef sequence<long> _name-X;", "callback long =test;",
    "readonly long = x; long =test long implementsName long implements-X", "interface_ 😀NaN truefalse",
    ' "without a closing quote', ' /* a\u2028end */ // more\u2029 x', "1.23e2 -.44E+2 0x0F 09 0009",
  ].join("\r\n")
  const cm=CodeMirror(root,{value:source, mode:"text/x-webidl"})
  const out=[cm.getHelper(CodeMirror.Pos(0,0),"hintWords"),runModeTranscript("text/x-webidl",doc.querySelector("#code").value),runModeTranscript("webidl",source)]
  const mode=CodeMirror.getMode({},"webidl"),st=CodeMirror.startState(mode)
  function scan(line,state,pos=0,start=pos,hidden=0,once=false) {
    const s = new CodeMirror.StringStream(line,4)
    s.pos=pos; s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos
      out.push([s.start,mode.token(s,state),s.pos])
      if(once||s.eol())break
      if(s.pos<=before) throw Error("Web IDL tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan('xxinterface',st,2,0,2)
  scan('Name',st)
  scan('xxinterface',st,2,2,2)
  const copy=CodeMirror.copyState(mode,st)
  scan(' /*comment',st)
  scan('Other',copy)
  scan(' end*/ Name',st)
  scan('😀123',st,1,0,1,true)
  scan('x',st,4,0,0,true)
  return JSON.stringify(out)
}
