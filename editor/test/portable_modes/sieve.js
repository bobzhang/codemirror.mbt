ADDON_UPSTREAM.push('mode/sieve/sieve.js')
ADDON_CASES.runmode_sieve = async () => {
  const response = await fetch('/.repos/codemirror5/mode/sieve/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({indentUnit: 3}, 'application/sieve')
  const state = CodeMirror.startState(mode, 7)
  const line = (state, text) => {
    const stream = new CodeMirror.StringStream(text, 4)
    const tokens = []
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, state)
      tokens.push([stream.pos, style])
    }
    return [tokens, mode.indent(state, 'next'), mode.indent(state, '}')]
  }
  const begin = line(state, 'if ({')
  const copy = CodeMirror.copyState(mode, state)
  const nested = new CodeMirror.StringStream('😀if')
  nested.start = 1
  nested.pos = 2
  const style = mode.token(nested, state)
  return JSON.stringify([
    [begin, line(copy, ')}'), line(state, 'else'), line(copy, '))'), [nested.pos, style]],
    runModeTranscript('application/sieve', doc.querySelector('#code').value),
    runModeTranscript('sieve', [
      'text:   # note', '😀#tail', '..if', ' .', '', '.', 'if :32abc 10K 3g9 true IF !if',
      '/*open*', '/', '*/false "open', 'require "continued\\', '  a\\"b"stop',
    ].join('\r\n')),
  ])
}
