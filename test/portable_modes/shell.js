ADDON_UPSTREAM.push("mode/shell/shell.js")
ADDON_CASES.runmode_shell = async place => {
  const response = await fetch("/.repos/codemirror5/mode/shell/index.html")
  const doc = new DOMParser().parseFromString(await response.text(),"text/html")
  const cm=CodeMirror(place,{mode:"text/x-sh"}), mode=cm.getMode(), state=CodeMirror.startState(mode)
  mode.token(new CodeMirror.StringStream('"abc'),state)
  const copy=CodeMirror.copyState(mode,state), stream=new CodeMirror.StringStream('$v"')
  const empty=[mode.token(stream,copy),stream.pos,mode.token(stream,copy),stream.pos]
  return JSON.stringify([mode.lineComment, mode.closeBrackets, mode.fold, cm.getHelper(CodeMirror.Pos(0,0),"hintWords"),
    runModeTranscript("text/x-sh", '"$😀foo"\n$(echo $😀foo)\n$😀foo\n😀x=1'),
    empty, mode.token(new CodeMirror.StringStream("echo"),state),
    runModeTranscript("application/x-sh",doc.querySelector("#code").value+'\r\nv=42 echo \\😀 "$' + 'x"\n<<- "終"\nf𠮷\n終\n$((a))')])
}
