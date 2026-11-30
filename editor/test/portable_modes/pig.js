ADDON_UPSTREAM.push("mode/pig/pig.js")
ADDON_CASES.runmode_pig = async place => {
  const response=await fetch("/.repos/codemirror5/mode/pig/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const cm=CodeMirror(place,{mode:"text/x-pig"})
  const custom={name:"pig",keywords:{SSX:true,GROUP:true},builtins:{"GROUP)":false},types:{},multiLineStrings:true}
  const mode=CodeMirror.getMode({},custom), s=CodeMirror.startState(mode)
  mode.token(new CodeMirror.StringStream("/*"),s)
  const copy=CodeMirror.copyState(mode,s)
  const split=[mode.token(new CodeMirror.StringStream("*/"),copy),mode.token(new CodeMirror.StringStream("ßx"),copy),
    mode.token(new CodeMirror.StringStream("ßx"),s)]
  return JSON.stringify([cm.getHelper(CodeMirror.Pos(0,0),"hintWords"), split,
    runModeTranscript(custom,"ßx group) 'abc\n 𠮷'"),
    runModeTranscript("text/x-pig",doc.querySelector("#code").value+"\r\nLOAD group.$0; COUNT(int) --😀")])
}
