ADDON_UPSTREAM.push('mode/eiffel/eiffel.js')
ADDON_CASES.runmode_eiffel = async () => {
  const response = await fetch('/.repos/codemirror5/mode/eiffel/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({}, 'text/x-eiffel')
  const state = CodeMirror.startState(mode)
  const step = (state, line, start = 0, pos = start) => {
    const stream = new CodeMirror.StringStream(line)
    stream.start = start
    stream.pos = pos
    const style = mode.token(stream, state)
    return [stream.pos, style]
  }
  const open = step(state, '"open%')
  const copy = CodeMirror.copyState(mode, state)
  return JSON.stringify([
    [open, step(copy, '"'), step(copy, 'class'), step(state, 'class'),
      step(copy, '😀ABC', 1, 2), step(copy, '😀.1', 1, 3), step(copy, 'and then', 0, 4),
      step(copy, 'bad.123', 0, 4), step(copy, 'xyz', 3, 0)],
    runModeTranscript('text/x-eiffel', doc.querySelector('#code').value),
    runModeTranscript('eiffel', [
      'if CLASS Foo True true X? 0b01 0C77 0xFE 0xB 1.c! 0b.2',
      '%. 😀 -- words', '"open%"still😀', '', 'close" := ++',
      "'a%%' 'continue%", "'ABC",
    ].join('\r\n')),
  ])
}
