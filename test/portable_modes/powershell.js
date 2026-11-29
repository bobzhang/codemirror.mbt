ADDON_UPSTREAM.push('mode/powershell/powershell.js')
ADDON_CASES.runmode_powershell = async () => {
  const get = async path => (await fetch('/.repos/codemirror5/' + path)).text()
  const [page, harness, suite] = await Promise.all([
    get('mode/powershell/index.html'), get('test/mode_test.js'), get('mode/powershell/test.js')
  ])
  const names = [], test = (name, run) => { run(); names.push(name) }
  new Function('test', 'Failure', harness)(test, Error)
  new Function('test', suite)(test)
  const demo = new DOMParser().parseFromString(page, 'text/html').querySelector('textarea').value
  const mode = CodeMirror.getMode({}, 'powershell'), state = CodeMirror.startState(mode)
  function line(st, text, origin = 0) {
    const stream = new CodeMirror.StringStream(text, 4), out = []
    stream.pos = stream.lineStart = origin
    for (let i = 0; !stream.eol(); ++i) {
      if (i > text.length * 4 + 3) throw Error('PowerShell did not advance')
      stream.start = stream.pos
      const style = mode.token(stream, st)
      out.push([stream.pos, style])
    }
    return out
  }
  const rewound = CodeMirror.startState(mode), probes = []
  for (const text of ['a' + '-'.repeat(16), 'if'.padEnd(17), '-v' + 'x'.repeat(15)]) {
    const stream = new CodeMirror.StringStream(text)
    stream.pos = -2 * text.length
    for (let i = 0; i < 12; i++) {
      stream.start = stream.pos
      const style = mode.token(stream, rewound)
      probes.push([stream.pos, style])
    }
  }
  const rows = [line(state, '@"'), line(state, 'A$("B$(1+2)C")D😀')]
  rows.push(line(state, 'value $('))
  const copy = CodeMirror.copyState(mode, state)
  rows.push(line(state, '1)original'), line(copy, '2)copy'), line(state, 'z"@;42', 1), line(copy, '"@'), line(copy, 'Get-ChildItem'))
  return JSON.stringify([names, probes, rows, runModeTranscript('application/x-powershell', demo),
    runModeTranscript('powershell', "0xeL 12. 1.e2 .2dKB 12.5e-2tb C:\\test get-x--- $$ $? ${abc\nb😀} <# x\n#> @("),
    runModeTranscript('powershell', 'if-or -Icontains-foo abc--- @\"x @q A: _:' )])
}
