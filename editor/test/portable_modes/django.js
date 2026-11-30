ADDON_UPSTREAM.push('addon/mode/overlay.js', 'mode/xml/xml.js', 'mode/javascript/javascript.js',
  'mode/css/css.js', 'mode/htmlmixed/htmlmixed.js', 'mode/django/django.js')
ADDON_CASES.runmode_django = async () => {
  const page = await (await fetch('/.repos/codemirror5/mode/django/index.html')).text()
  const demo = new DOMParser().parseFromString(page, 'text/html').querySelector('textarea').value
  const rows = []
  for (const spec of ['django:inner', 'text/x-django']) {
    const mode = CodeMirror.getMode({indentUnit: 2}, spec), state = CodeMirror.startState(mode)
    function line(st, text, origin = 0) {
      const stream = new CodeMirror.StringStream(text, 4), out = []
      stream.pos = stream.lineStart = origin
      let calls = 0
      while (!stream.eol()) {
        if (++calls > text.length * 5 + 8) throw Error('Django failed to advance')
        stream.start = stream.pos
        const style = mode.token(stream, st)
        out.push([stream.pos, style])
      }
      return out
    }
    rows.push(line(state, '<script>/* {% if x.y|lower and 1.23 or 12.8x %} {{ "open'))
    const copy = CodeMirror.copyState(mode, state)
    rows.push(line(copy, 'x" }} */ log(1);</script>'), line(state, '😀" }} */ const n = 1;</script>'))
    rows.push(line(state, '{# a\u2028#}'), line(state, 'more#} {% comment %}😀'), line(state, '{%\tendcomment %}'))
    rows.push(line(state, '{{x.!😀y|default:"😀"}} {% if x==y and x in z %}'), line(state, 'xx<tag>{% if x %}', 2))
  }
  return JSON.stringify([runModeTranscript('text/x-django', demo),
    runModeTranscript('django', '<style>a{color:red}</style>\n{{ name }}\n# {{ var|upper }}'), rows])
}
