ADDON_UPSTREAM.push("mode/julia/julia.js")
ADDON_CASES.runmode_julia = async () => {
  const response = await fetch("/.repos/codemirror5/mode/julia/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-julia", doc.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit: 4}, "text/x-julia")
  const state = CodeMirror.startState(mode)
  function scan(line, s) {
    out.push(mode.indent(s, line.trimStart()))
    const stream = new CodeMirror.StringStream(line, 4)
    while (!stream.eol()) {
      stream.start = stream.pos
      const style = mode.token(stream, s)
      out.push([stream.current(), style, stream.pos])
      if (stream.pos <= stream.start) throw Error("Julia made no progress")
    }
  }
  scan("function M.f😀(a::Dict{String,Tuple{Int}})", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("  #= outer #= inner", state)
  scan("  0x1im + 0b110 + .25f2 + '\\U0001F600'", copy)
  scan(" =# 😀 =# a[end:-1:1]'''", state)
  scan("  :name @macro! in isa(x) ∘ ÷= === !== .. ....", copy)
  scan("end", state)
  scan("end", copy)
  // Multiplex presents a freshly truncated view of a large outer line for each inner token.
  const embedded = CodeMirror.multiplexingMode(CodeMirror.getMode({indentUnit: 4}, "text/plain"),
    {open: "<%", close: "%>", mode, delimStyle: "meta"})
  const embeddedState = CodeMirror.startState(embedded)
  const line = " ".repeat(1 << 20) + "<%" + "x∘x; ".repeat(512) + "%>"
  const stream = new CodeMirror.StringStream(line, 4)
  const counts = new Map()
  while (!stream.eol()) {
    stream.start = stream.pos
    const style = embedded.token(stream, embeddedState)
    if (stream.pos <= stream.start) throw Error("Embedded Julia made no progress")
    const key = [style, stream.pos - stream.start].join("/")
    counts.set(key, (counts.get(key) || 0) + 1)
  }
  out.push([stream.pos, [...counts]])
  return JSON.stringify(out)
}
