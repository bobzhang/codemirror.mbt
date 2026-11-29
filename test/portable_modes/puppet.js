ADDON_UPSTREAM.push("mode/puppet/puppet.js")
ADDON_CASES.runmode_puppet = async () => {
  const response = await fetch("/.repos/codemirror5/mode/puppet/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-puppet", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({}, "text/x-puppet")
  const state = CodeMirror.startState(mode)
  function scan(line, target) {
    const s = new CodeMirror.StringStream(line, 4)
    while (!s.eol()) {
      s.start = s.pos
      const style = mode.token(s, target)
      out.push([s.current(), style, s.pos])
      if (s.pos <= s.start) throw Error("Puppet made no progress")
    }
  }
  scan('class my::pkg {', state)
  scan('  @@my::resource { "label ${ns::Value} 😀', state)
  const copy = CodeMirror.copyState(mode, state)
  scan(' continued" ensure => present }', copy)
  scan('$::x" }', state)
  out.push(runModeTranscript("text/x-puppet", "include foo::bar\nFile['name'] -> my::entry { max(2) }\n𠮷f("))
  return JSON.stringify(out)
}
