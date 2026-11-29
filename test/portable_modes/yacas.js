ADDON_UPSTREAM.push('mode/yacas/yacas.js')
ADDON_CASES.runmode_yacas = async () => {
  const response = await fetch('/.repos/codemirror5/mode/yacas/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({indentUnit: 3}, 'text/x-yacas')
  const state = CodeMirror.startState(mode)
  const line = (state, text) => {
    const stream = new CodeMirror.StringStream(text, 4)
    const spans = []
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, state)
      if (stream.pos <= stream.start) throw new Error('No progress in Yacas fixture')
      spans.push([stream.pos, style])
    }
    return [spans, ['x', ']', ');', ')'].map(s => {
      const indent = mode.indent(state, s)
      return indent === CodeMirror.Pass ? 'pass' : indent
    })]
  }
  const begin = line(state, 'For (x)')
  const copy = CodeMirror.copyState(mode, state)
  return JSON.stringify([
    [begin, line(copy, '['), line(copy, '];'), mode.indent(state, 'x'), line(state, ';'), line(copy, '/*'),
      line(copy, '*/'), line(state, '"open'), line(state, '"')],
    runModeTranscript('text/x-yacas', doc.querySelector('#yacasCode').value),
    runModeTranscript('yacas', [
      '10 # F(x_IsList, _x) := .5E-2 + 2.e3;', "Association'Create($x);",
      '"open\\"x', '  😀" /* too', '  𐐀 */ // ok',
    ].join('\r\n')),
  ])
}
