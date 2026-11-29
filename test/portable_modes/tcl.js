ADDON_UPSTREAM.push('mode/tcl/tcl.js')
ADDON_CASES.runmode_tcl = async () => {
  const response = await fetch('/.repos/codemirror5/mode/tcl/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({}, 'text/x-tcl')
  const state = CodeMirror.startState(mode)
  const step = (state, text, pos, start = pos) => {
    const stream = new CodeMirror.StringStream(text)
    stream.pos = pos
    stream.start = start
    const style = mode.token(stream, state)
    return [stream.pos, style]
  }
  const open = step(state, '#* comment', 0)
  const copy = CodeMirror.copyState(mode, state)
  return JSON.stringify([
    [open, step(copy, '*#', 0), step(state, 'still a comment', 0),
      step(copy, 'breaK', 2, 0), step(copy, '😀set', 2, 1),
      step(copy, 'for', 3, 0)],
    runModeTranscript('text/x-tcl', doc.querySelector('#code').value),
    runModeTranscript('tcl', [
      'while ( "one', '  two" )', "if('word') elseif('string')", 'breaK TCl 😀set',
      '$x.y:{$arg}} 12.E42 +*=<>|', '"tricky /"/', '#  [  [ ]]]# ignored', ' ] ] # out',
      '#* *', '#still', '*# set', '# full line',
    ].join('\r\n')),
  ])
}
