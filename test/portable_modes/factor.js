ADDON_UPSTREAM.push('addon/mode/simple.js', 'mode/factor/factor.js')
ADDON_CASES.runmode_factor = async () => {
  const up = await (await fetch('/.repos/codemirror5/mode/factor/index.html')).text()
  const doc = new DOMParser().parseFromString(up,'text/html')
  const mode = CodeMirror.getMode({},'text/x-factor'), state = CodeMirror.startState(mode)
  const step = (st,text,pos=0) => {
    const stream = new CodeMirror.StringStream(text)
    stream.start = stream.pos = pos
    const style = mode.token(stream,st)
    return [stream.pos,style,mode.indent(st,'')===CodeMirror.Pass]
  }
  const enter=step(state,'USING:α')
  const copy=CodeMirror.copyState(mode,state)
  return JSON.stringify([
    enter, step(copy,';'), step(state,'{'), step(copy,'{'),
    runModeTranscript('text/x-factor',doc.querySelector('textarea').value),
    runModeTranscript('factor',[
      '#!factor', 'M: 👾 def', 'GENERIC name ( a -- b ) ;', ':: f ( -- )', 'IN: x USE: y',
      'USING:x y ;tail', 'M: named', 'SYMBOL: name', 'STRING: ;', 'W"open', '😀" done',
      '3 4  5😀 6 0b,10 0xb,0 0o77!', '"""line', 'end""" <a> x* x[ ] t PRIVATE>',
    ].join('\r\n')),
  ])
}
