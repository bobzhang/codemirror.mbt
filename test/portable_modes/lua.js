ADDON_UPSTREAM.push('mode/lua/lua.js')
ADDON_CASES.runmode_lua = async () => {
  const response = await fetch("/.repos/codemirror5/mode/lua/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  const spec = {name: "lua", specials: ["my_[0-9]+", "A.B"]}
  const mode = CodeMirror.getMode({indentUnit: 3}, spec)
  const state = CodeMirror.startState(mode, 4)
  const out = [mode.name, mode.lineComment, mode.blockCommentStart, mode.blockCommentEnd,
    [" end", "until", "ELSE", "}", "end of"].map(s => mode.electricInput.test(s))]
  function scan(line, st, start = 0, pos = start) {
    const stream = new CodeMirror.StringStream(line, 4)
    stream.start = start
    stream.pos = pos
    do {
      const before = stream.pos
      const style = mode.token(stream, st)
      out.push([stream.start, stream.pos, style])
      if (before < line.length && stream.pos <= before) throw new Error("Lua made no progress")
      stream.start = stream.pos
    } while (!stream.eol())
    out.push(["indent", mode.indent(st, ""), mode.indent(st, "ENDing"), mode.indent(st, " elseif")])
  }
  scan("funcTION f() if 1 then", state)
  scan("--[[=[ first", state)
  const copy = CodeMirror.copyState(mode, state)
  scan("]=] end", state)
  scan("   still comment", copy)
  scan("]=] end", copy)
  scan("xreturn", state, 1, 2)
  scan("iO😀open", state, 0, 4)
  scan("io\u2028open", state, 0, 3)
  scan("mathXabs", state, 0, 5)
  scan("ending", state, 1, 9)
  return JSON.stringify([runModeTranscript("text/x-lua", doc.querySelector("#code").value),
    runModeTranscript(spec, [
      "MY_12 a-b my_x Print stringXchar os0date",
      "if a.b then -- comment", "x=[==[ hi", "     ]=]", "]==] xyz",
      "--[=[not a continued comment", "  local 😀=1e%q", "'continued\\",
      "    end' end", "--[[ hi ]]]]", "([==bad", "]===]]==]",
    ].join("\r\n")), out])
}
