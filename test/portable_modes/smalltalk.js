ADDON_UPSTREAM.push('mode/smalltalk/smalltalk.js')
ADDON_CASES.runmode_smalltalk = async () => {
  const response = await fetch('/.repos/codemirror5/mode/smalltalk/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({indentUnit: 4}, 'text/x-stsrc')
  const state = CodeMirror.startState(mode)
  const lines = ['[', '\t| temporary |', '  [', '', '  "continued', '    ]', '" ]', ']']
  const indents = lines.map(line => {
    if (!line) mode.blankLine(state)
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      mode.token(stream, state)
    }
    return [mode.indent(state, 'next'), mode.indent(state, ']')]
  })
  const nested = new CodeMirror.StringStream('self xyz')
  nested.pos = 5
  const nestedStyle = mode.token(nested, CodeMirror.startState(mode))
  return JSON.stringify([
    indents, [nested.pos, nestedStyle],
    runModeTranscript('text/x-stsrc', doc.querySelector('#code').value),
    runModeTranscript('smalltalk', [
      '😀$😀 . #𐐀 #. #\'a', "  b' . self; yourself. myself 16rFF",
      '$<LF> $<missing next> [| a 😀', '  b | "open', '', '" nil ]',
    ].join('\r\n')),
  ])
}
