ADDON_UPSTREAM.push('mode/nginx/nginx.js')
ADDON_CASES.runmode_nginx = async () => {
  const response = await fetch('/.repos/codemirror5/mode/nginx/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const mode = CodeMirror.getMode({indentUnit: 3}, 'text/x-nginx-conf')
  const state = CodeMirror.startState(mode, 4)
  const line = (state,text) => {
    const stream = new CodeMirror.StringStream(text)
    const out = []
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream,state)
      if (stream.pos <= stream.start) throw new Error('No progress in NGINX fixture')
      out.push([stream.pos, style])
    }
    return [out, mode.indent(state,'next'), mode.indent(state,'}')]
  }
  const open = line(state, '@media { { 😀if')
  const copy = CodeMirror.copyState(mode,state)
  const nested = new CodeMirror.StringStream('😀root;')
  nested.start = 1
  nested.pos = 2
  const style = mode.token(nested,state)
  return JSON.stringify([
    [open, line(copy, '; } }'), line(state, 'xyz'), [nested.pos, style]],
    runModeTranscript('text/x-nginx-conf', doc.querySelector('#code').value),
    runModeTranscript('nginx', [
      'server { root x; break include; }', 'foo#tail', '/*open*', '/', '*/<! --', '-->',
      "'a\\", "  𐐀' !  important", '@media { selector~=', '{ 😀if', '; } }',
    ].join('\r\n')),
  ])
}
