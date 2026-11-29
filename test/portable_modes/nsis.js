ADDON_UPSTREAM.push('addon/mode/simple.js', 'mode/nsis/nsis.js')
ADDON_CASES.runmode_nsis = async () => {
  const demo = await (await fetch('/.repos/codemirror5/mode/nsis/index.html')).text()
  const sample = new DOMParser().parseFromString(demo, 'text/html').querySelector('textarea').value
  const mode = CodeMirror.getMode({indentUnit:3}, 'text/x-nsis')
  const state = CodeMirror.startState(mode)
  const step = (s, text, offset=0) => {
    const stream = new CodeMirror.StringStream(text,4)
    stream.pos = stream.start = offset
    const style = mode.token(stream,s)
    return [stream.pos, style, ['', '!macroend', '${GetSize} FunctionEnd'].map(t=>mode.indent(s,t))]
  }
  const begin = step(state,'\tFuNcTiOn')
  const copy = CodeMirror.copyState(mode,state)
  return JSON.stringify([
    begin, step(copy,' !macroend'), step(copy,'  SectionGroup'), step(copy,'  FunctionEnd'),
    step(state,'/*'), step(state,'ignored*/'), step(state,'xx!endif',2),
    runModeTranscript('text/x-nsis',sample),
    runModeTranscript('nsis', [
      '!insertmacro "foo" ${AndIf} ${AtMostWin2008R2} ${MementoSectionRestore}',
      ' un.components ${WordFind2XS} ${IsWinXP} $R0.test $(a:b) ${!name.test}',
      'MessageBox MB_YESNO UN.Directory X-86-AnSi amd64-unicode',
      '12😀x 12,34 -0xa,c +0o7 0b,10 0O89',
      '`a\\`b` \'half\\\u2028read # end', '/* a', 'b */ ; rest',
    ].join('\r\n')),
  ])
}
