ADDON_UPSTREAM.push("mode/ruby/ruby.js","mode/haml/haml.js")
ADDON_CASES.runmode_haml = async () => {
  const response = await fetch("/.repos/codemirror5/mode/haml/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-haml",doc.querySelector("textarea").value)]
  const m = CodeMirror.getMode({indentUnit:2},"text/x-haml")
  function scan(st,line) {
    const s = new CodeMirror.StringStream(line,4)
    let empty = 0
    while (!s.eol()) {
      s.start = s.pos
      const style = m.token(s,st)
      out.push([s.current(),style,s.pos])
      empty = s.pos === s.start ? empty + 1 : 0
      if (empty > 5) throw Error("Haml did not advance")
    }
  }
  const state = CodeMirror.startState(m)
  scan(state, "%p.title(a=\"x #{a}")
  const copy = CodeMirror.copyState(m,state)
  scan(copy,"done\") branch")
  scan(state,"done\") original")
  for (const line of ["-# 😀","  child", "%abc.x= render foo,","  bar",
      "%tag{%rest\u2028<span>ok", "<script>","const x = 1","</script>"]) scan(state,line)
  return JSON.stringify(out)
}
