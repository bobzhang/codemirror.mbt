ADDON_UPSTREAM.push('mode/mllike/mllike.js')
ADDON_CASES.runmode_mllike = async place => {
  const response = await fetch("/.repos/codemirror5/mode/mllike/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const ocaml = doc.querySelector("#ocamlCode").value, fs = doc.querySelector("#fsharpCode").value
  const custom = {name:"mllike", slashComments:true, extraWords:{let:"atom", "𠮷":"property", xyz:"def"}}
  const out = []
  for (const spec of ["mllike", "text/x-ocaml", "text/x-fsharp", "text/x-sml", custom]) {
    const cm = CodeMirror(place, {mode:spec})
    const m = cm.getMode()
    out.push([m.name, m.lineComment, m.blockCommentStart, m.blockCommentEnd,
      cm.getHelper(CodeMirror.Pos(0, 0), "hintWords")])
    out.push(runModeTranscript(spec, ["let Linked = Seq int abstype raise", "// test", "𠮷 xyz",
      "(*) (* nested (*x*) end", " *) ;;", "{|foo", "|} 0b10xA0o7 0o8 2.9E-+4",
      '~arg ?test `Some "a\\"b"', "a\u2028b"].join("\r\n")))
  }
  const mode = CodeMirror.getMode({}, custom), state = CodeMirror.startState(mode)
  function step(line,pos,start,st) {
    const stream = new CodeMirror.StringStream(line)
    stream.start=start; stream.pos=pos
    const style=mode.token(stream,st)
    return [stream.pos,style]
  }
  out.push(step("(* x",0,0,state))
  const copy=CodeMirror.copyState(mode,state)
  out.push(step("*)",0,0,state),step("inner (*x",0,0,copy),step("let",0,0,state),
    step("abc *)",0,0,copy),step("*)",0,0,copy),step("xlet",2,1,state),
    step("😀let",1,1,state),step("let",7,0,state))
  return JSON.stringify([out, runModeTranscript("text/x-ocaml", ocaml), runModeTranscript("text/x-fsharp", fs)])
}
