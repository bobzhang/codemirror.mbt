ADDON_UPSTREAM.push('mode/d/d.js')
ADDON_CASES.runmode_d = async () => {
  const response = await fetch('/.repos/codemirror5/mode/d/index.html')
  const doc = new DOMParser().parseFromString(await response.text(), 'text/html')
  const lines = [
    'module app;', '@safe int main() {', '\tforeach_reverse (x; data) {',
    'auto n = 0xFF.u + 123abc;', '/+ outer /+ inside +/ return true;',
    '/* open', '  close */ "continued\\', '  here" // done', '}', '}',
  ]
  const out = [
    runModeTranscript('text/x-d', doc.querySelector('textarea').value),
    runModeTranscript('text/x-d', lines.join('\r\n')),
    runModeTranscript('d', 'int @safe foreach'),
  ]
  const mode = CodeMirror.getMode({indentUnit:3}, 'text/x-d')
  out.push([mode.electricChars, mode.blockCommentStart, mode.blockCommentEnd,
    mode.blockCommentContinue, mode.lineComment, mode.fold])
  function scan(m, state, text, pos=0, start=pos, hidden=0) {
    const s = new CodeMirror.StringStream(text, 4)
    s.pos = pos
    s.start = start
    s.hideFirstChars(hidden, () => {
      do {
        const before = s.pos
        const style = m.token(s, state)
        out.push([s.start, s.pos, style ?? null, ...['x','{','}',')'].map(t => {
          const n = m.indent(state,t)
          return n === CodeMirror.Pass ? 'Pass' : n
        })])
        if (s.eol()) break
        if (s.pos <= before) throw Error('D failed to advance')
        s.start = s.pos
      } while (!s.eol())
    })
  }
  const state = CodeMirror.startState(mode, 2)
  scan(mode,state,'xx\tif (condition',2,2,2)
  scan(mode,state,'  ) { /+ start')
  const fork = CodeMirror.copyState(mode,state)
  scan(mode,state,'x +/ return')
  scan(mode,fork,'+/{ int a; }')
  for (const [line,start,pos] of [['xwhile',1,3],['😀name',1,1],['xint',1,8]])
    scan(mode,CodeMirror.startState(mode),line,pos,start)
  const keywords = {custom:1, later:1}
  const custom = CodeMirror.getMode({indentUnit:3}, {
    name:'d', keywords, blockKeywords:{custom:1}, builtin:{built:1},
    atoms:{yes:1}, statementIndentUnit:7, multiLineStrings:true,
    hooks:{
      '@'(s, st) { out.push([s.pos,st.indented,st.startOfLine]); s.eatWhile(/\w/); return 'meta' },
      '~'(s) { s.eat('!'); return false },
      '?'() { return null },
    },
  })
  const cs = CodeMirror.startState(custom,2)
  scan(custom,cs,'custom built yes @test ~!x ?')
  scan(custom,cs,'later "open')
  scan(custom,cs,'  closed"')
  return JSON.stringify(out)
}
