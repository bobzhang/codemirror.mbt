ADDON_UPSTREAM.push("addon/mode/multiplex.js","mode/ruby/ruby.js","mode/coffeescript/coffeescript.js",
  "mode/sass/sass.js","mode/stylus/stylus.js","mode/textile/textile.js","mode/htmlembedded/htmlembedded.js",
  "mode/slim/slim.js")
ADDON_CASES.runmode_slim = async () => {
  const response=await fetch("/.repos/codemirror5/mode/slim/index.html")
  const html=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-slim",html.querySelector("textarea").value)]
  const mode=CodeMirror.getMode({indentUnit:2,tabSize:4},"text/x-slim")
  const state=CodeMirror.startState(mode)
  function scan(st,line) {
    const s=new CodeMirror.StringStream(line,4)
    let noProgress=0
    while(!s.eol()) {
      s.start=s.pos
      const style=mode.token(s,st)
      out.push([s.current(),style,s.pos])
      noProgress=s.start==s.pos?noProgress+1:0
      if(noProgress>8)throw Error("Slim did not advance")
    }
  }
  for(const line of ["ruby:","  a = 1","p#id.class Hello #{name}",'a(title="a#{user}") x',
    "erb:","  <%= user.name %>","p hello","sass:","  .x","    color: red",
    "textile:","  h1. Title", "javascript:","  \u0027a\\"])scan(state,line)
  const fork=CodeMirror.copyState(mode,state)
  scan(fork,"  fork'")
  scan(state,"  original'")
  return JSON.stringify(out)
}
