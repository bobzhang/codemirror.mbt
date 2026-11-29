ADDON_UPSTREAM.push("mode/cobol/cobol.js")
ADDON_CASES.runmode_cobol = async () => {
  const response=await fetch("/.repos/codemirror5/mode/cobol/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const mode=CodeMirror.getMode({indentUnit:4},"text/x-cobol"), s=CodeMirror.startState(mode)
  const initial=mode.indent(s,""), quote=new CodeMirror.StringStream('       "abc',4)
  while (!quote.eol()) {quote.start=quote.pos; mode.token(quote,s)}
  const copy=CodeMirror.copyState(mode,s)
  const close=new CodeMirror.StringStream("x'")
  const states=[mode.token(close,copy),mode.token(new CodeMirror.StringStream("x"),s)]
  const hidden=new CodeMirror.StringStream("😀000000*ok",4)
  hidden.start=hidden.pos=8
  const comment=hidden.hideFirstChars(2,()=>mode.token(hidden,copy))
  return JSON.stringify([initial,mode.indent(s,""),states,comment,hidden.pos,
    runModeTranscript("text/x-cobol",doc.querySelector("#code").value+"\r\n😀1234*𠮷\n\tMOVE -2e+ TO x\n"+" ".repeat(70)+"ADDtail")])
}
