ADDON_UPSTREAM.push('mode/forth/forth.js')
ADDON_CASES.runmode_forth = async () => {
  const response = await fetch('/.repos/codemirror5/mode/forth/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({}, 'text/x-forth')
  const state = CodeMirror.startState(mode)
  const step = (state, line, pos = 0) => {
    const stream = new CodeMirror.StringStream(line)
    stream.start = stream.pos = pos
    const style = mode.token(stream, state)
    return [stream.pos, style]
  }
  const declaration = step(state, ': Straße')
  const copy = CodeMirror.copyState(mode, state)
  const branches = [
    declaration, step(copy, ';'), step(copy, 'variable local'), step(copy, 'local'),
    step(state, 'local'), step(state, 'STRASSE'), step(copy, 'STRASSE'),
  ]
  const embedded = new CodeMirror.StringStream('prefix😀 DUP  ')
  embedded.start = 1
  embedded.pos = 9
  const embeddedStyle = mode.token(embedded, copy)
  const positions = [
    step(copy, 'XX😀  end', 3), step(copy, 'word', 10), [embedded.pos, embeddedStyle],
  ]
  return JSON.stringify([
    branches, positions,
    runModeTranscript('text/x-forth', doc.querySelector('#code').value),
    runModeTranscript('forth', [
      'variable Straße STRASSE STRAẞE varıable a 2constant 𐐨 𐐀',
      ':noname\u00a0  POSTPONE dup  postpone value [  [\'] word  ] ;',
      '( hi) .( hi😀) S" hello" C" open', '.(x s" \\ tail',
      '.5 -1. +1.e2 0xff 0b0001 0o7 -0x1 0b2 Infinity inf 1e99999 1_0',
      '68719476735 68719476735.00000001 0xfffffffff 0xfffffffffffffff',
    ].join('\r\n')),
  ])
}
