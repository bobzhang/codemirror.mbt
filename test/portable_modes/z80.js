ADDON_UPSTREAM.push('mode/z80/z80.js')
ADDON_CASES.runmode_z80 = async () => {
  const response = await fetch("/.repos/codemirror5/mode/z80/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const extras = [
    "label: ld a,42", "\t LD a,0d 12h 77o 11B", " jr NZ,12", " rst z 8",
    " lx ixh slia", " lea.lil iy, $fF", " b_call z", " ldir.foo bc.unknown",
    "#define X", " #include", ".db 'a','\\n','𠮷',%11", "😀; comment", '  "a\\\"b"',
    "  ind indm indmr in2r otir otirx", "   rsmix z / stmix pe",
  ].join("\r\n")
  const mode = CodeMirror.getMode({}, "text/x-ez80")
  const state = CodeMirror.startState(mode)
  function token(line, start, pos, state, hidden = 0) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = start
    stream.pos = pos
    const style = stream.hideFirstChars(hidden, () => mode.token(stream, state))
    return [stream.pos, style]
  }
  const result = [token("  ld", 2, 2, state)]
  const copy = CodeMirror.copyState(mode, state)
  result.push(token("  jp", 2, 2, state), token("  a", 2, 2, copy), token("  a", 2, 2, state))
  result.push(token(" >>lea.l", 3, 3, state, 3), token("  ???", 1, 8, state))
  const sample = doc.querySelector("#code").value
  return JSON.stringify([result, ...["text/x-z80", "text/x-ez80"].map(mime => runModeTranscript(mime, sample + "\n" + extras))])
}
