ADDON_UPSTREAM.push("mode/soy/soy.js")
ADDON_CASES.runmode_soy = async () => {
  const res = await fetch("/.repos/codemirror5/mode/soy/index.html")
  const doc = new DOMParser().parseFromString(await res.text(),"text/html")
  const out = [runModeTranscript("text/x-soy",doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit:2}, "text/x-soy")
  function scan(st,line, maxEmpty = 5) {
    const s = new CodeMirror.StringStream(line,4)
    let empty = 0
    while (!s.eol()) {
      s.start = s.pos
      const style = mode.token(s,st)
      out.push([s.current(),style,s.pos])
      empty = s.pos === s.start ? empty + 1 : 0
      if (empty > maxEmpty) throw Error("Soy did not advance")
    }
  }
  const state = CodeMirror.startState(mode)
  scan(state,"{template .main}")
  scan(state,'  {let $part kind="js"}')
  scan(state,"    const f = {$ij.fn};")
  const copy = CodeMirror.copyState(mode,state)
  scan(copy,"  {/let}")
  scan(copy,"  <em>{$part}</em>")
  scan(state,"    let s = '😀'")
  scan(state,"  {/let}")
  scan(state,"  {literal}<b>{kept}</b>{/literal}")
  scan(state,"{/template}")
  // The raw Soy mode unwinds 13 parser frames before consuming the first ].
  const nested = CodeMirror.startState(mode)
  scan(nested, "{@param x: " + "[f: ".repeat(6) + "string],", 13)
  scan(nested, "next: string]]]]]}")
  const successive = CodeMirror.startState(mode)
  for (const line of ['{template .one kind="js"}', '  var {$ij.name}', '{/template}',
                     '{template .two kind="js"}', '  \\u0061();', '{/template}']) scan(successive,line)
  return JSON.stringify(out)
}
