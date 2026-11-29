ADDON_UPSTREAM.push("mode/velocity/velocity.js")
ADDON_CASES.runmode_velocity = async () => {
  const response = await fetch("/.repos/codemirror5/mode/velocity/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const m = CodeMirror.getMode({}, "text/velocity"), state = CodeMirror.startState(m)
  const out = [m.lineComment, m.blockCommentStart, m.blockCommentEnd, m.fold,
    runModeTranscript("text/velocity", doc.querySelector("textarea").value)]
  function scan(st,line,pos = 0, start = pos) {
    const s = new CodeMirror.StringStream(line)
    s.pos = pos; s.start = start
    while (!s.eol()) {
      const p = s.pos, style = m.token(s, st)
      out.push([s.current(), style, s.pos])
      if (s.pos <= p) throw Error("Velocity did not advance")
      s.start = s.pos
    }
  }
  scan(state, '#set($a = "abc')
  const copy = CodeMirror.copyState(m,state)
  scan(copy, '  xy $user.method()")')
  scan(state, '  other")')
  scan(state, ' # [ [ 😀')
  scan(state, ' ] ] # end $foreach.first.')
  scan(state, '#* comment')
  scan(state, '*# #@define( $!bodyContent $FOO 12.x~')
  scan(state,'#prefix#end',7,0)
  return JSON.stringify(out)
}
