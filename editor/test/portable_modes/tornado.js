ADDON_UPSTREAM.push('addon/mode/overlay.js', 'mode/xml/xml.js', 'mode/javascript/javascript.js',
  'mode/css/css.js', 'mode/htmlmixed/htmlmixed.js', 'mode/tornado/tornado.js')
ADDON_CASES.runmode_tornado = async () => {
  const page = await (await fetch('/.repos/codemirror5/mode/tornado/index.html')).text()
  const demo = new DOMParser().parseFromString(page, 'text/html').querySelector('textarea').value
  const rows = []
  for (const spec of ['tornado:inner', 'text/x-tornado']) {
    const mode = CodeMirror.getMode({indentUnit: 2}, spec)
    const state = CodeMirror.startState(mode)
    function line(st, text) {
      const stream = new CodeMirror.StringStream(text, 4), out = []
      let calls = 0
      while (!stream.eol()) {
        if (++calls > text.length * 4 + 8) throw Error('Tornado failed to advance')
        stream.start = stream.pos
        const style = mode.token(stream, st)
        out.push([stream.pos, style])
      }
      return out
    }
    rows.push(line(state, '<style>a {color:red}</style><script>/* text {{'))
    const copy = CodeMirror.copyState(mode, state)
    rows.push(line(state, '😀if }} */ const x=1;</script>'), line(copy, ' else }} */ let x;</script>'))
    rows.push(line(state, '{# xif  xhtml_escape! if_more 😀if #} {% else %} {{f}}'))
  }
  return JSON.stringify([runModeTranscript('text/x-tornado', demo),
    runModeTranscript('tornado', '<style>😀f(){color:red}</style>\n{{ if }}\n<p>{%  continue %}</p>'),
    rows])
}
