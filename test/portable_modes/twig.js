ADDON_UPSTREAM.push('addon/mode/multiplex.js', 'mode/xml/xml.js', 'mode/javascript/javascript.js',
  'mode/css/css.js', 'mode/htmlmixed/htmlmixed.js', 'mode/twig/twig.js')
ADDON_CASES.runmode_twig = async () => {
  const src = await (await fetch('/.repos/codemirror5/mode/twig/index.html')).text()
  const demo = new DOMParser().parseFromString(src, 'text/html').querySelector('textarea').value
  const html = {name: 'twig', base: 'text/html'}, mode = CodeMirror.getMode({}, 'twig:inner')
  function line(state, text, origin = 0) {
    const stream = new CodeMirror.StringStream(text, 4), tokens = []
    stream.lineStart = origin
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, state)
      if (stream.pos <= stream.start) throw Error('Twig did not advance')
      tokens.push([stream.pos, style])
    }
    return tokens
  }
  const state = CodeMirror.startState(mode), rows = []
  for (const txt of ['{%- if x is divisible by(3) or y is same as(false) and z=2*3.14 -%}',
    '{{ same ask divisible  by true_ null }}', 'a{😀b {# comment', '😀#}#}} {{- z -=5 }}', '{{ "unterminated']) {
    rows.push(line(state, txt))
  }
  const copy = CodeMirror.copyState(mode, state)
  rows.push(line(copy, '😀" -}}'), line(state, 'raw string'), line(copy, 'aa{{x', 2))
  return JSON.stringify([rows, runModeTranscript('text/x-twig', demo), runModeTranscript(html, demo),
    runModeTranscript(html, "<b title='{{ x }}'>{% if ok %}<i>😀</i>{% endif %}</b>"),
    runModeTranscript(html, '<script>const x =\n1+{{ value }}+2;</script>'),
    runModeTranscript(html, 'a{# }} #}inside}}{{ x }}outside\n<p>{% test #}x</p>')])
}
