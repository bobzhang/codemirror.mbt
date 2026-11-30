ADDON_UPSTREAM.push("addon/mode/overlay.js","addon/mode/multiplex.js","addon/mode/simple.js",
  "mode/coffeescript/coffeescript.js","mode/stylus/stylus.js","mode/sass/sass.js","mode/pug/pug.js",
  "mode/handlebars/handlebars.js","mode/vue/vue.js")
ADDON_CASES.runmode_vue = async () => {
  const response = await fetch("/.repos/codemirror5/mode/vue/index.html")
  const html = new DOMParser().parseFromString(await response.text(), "text/html")
  const out = [runModeTranscript("text/x-vue",html.querySelector("textarea").value)]
  const mode = CodeMirror.getMode({indentUnit:2,tabSize:4},"script/x-vue")
  const state = CodeMirror.startState(mode)
  function scan(st,line) {
    const stream = new CodeMirror.StringStream(line,4)
    const indent = mode.indent(st,line.trimStart(),line)
    out.push(["indent",typeof indent==="number"?indent:null])
    let empty=0
    while (!stream.eol()) {
      stream.start=stream.pos
      const style=mode.token(stream,st)
      out.push([stream.current(),style,CodeMirror.innerMode(mode,st).mode.name])
      empty=stream.pos===stream.start?empty+1:0
      if(empty>8) throw Error("Vue did not advance")
    }
  }
  for(const l of ["<template>","  <b>{{ 😀 + user }}</b>","  {{open\u2028{{ok}}","</template>",
    "<script lang='coffee'>","  x = (a) -> a", "</script>", "<style lang='StYlUs'>","  a",
    "    color blue","</style>", "<template lang='handlebars'>","{{#if x}}","{{/if}}",
    "</template>", "<template lang='pug'>","div(a=left + right b=done)","</template>",
    "<template lang='vue-template'><template>"]) scan(state,l)
  const copy=CodeMirror.copyState(mode,state)
  scan(copy,"{{fork}}</template></template>")
  scan(state,"{{original}}</template></template>")
  for(const prefix of [""," "]) {
    const multiline=CodeMirror.startState(mode)
    for(const line of ["<style",prefix+"lang='scss'>","$value: red;","</style>"]) scan(multiline,line)
  }
  out.push(runModeTranscript({name:"vue-template",backdrop:"javascript"},"const x = {{ test }};"))
  const template=CodeMirror.getMode({}, "vue-template")
  const mixed=CodeMirror.multiplexingMode(CodeMirror.getMode({},"text/plain"),
    {open:"[",close:"]",mode:template})
  const chunks=256, line="["+"{{}}".repeat(chunks)+"]", stream=new CodeMirror.StringStream(line)
  const muxState=CodeMirror.startState(mixed)
  let seen=0, calls=0
  while(!stream.eol()) {
    stream.start=stream.pos
    if(mixed.token(stream,muxState)==="meta mustache") seen++
    if(++calls>chunks*4+6) throw Error("clipped Vue mustache stalled")
  }
  out.push(["clipped mustaches",seen,stream.pos])
  const nested=CodeMirror.multiplexingMode(mixed,{open:"(",close:")",mode:CodeMirror.getMode({},"text/plain")})
  const malformed="[{{{{](z)".repeat(512)
  function count(reader, line) {
    const st=CodeMirror.startState(reader), stream=new CodeMirror.StringStream(line)
    let calls=0,mustache=0
    while(!stream.eol()) {
      stream.start=stream.pos
      if(reader.token(stream,st)==="meta mustache") mustache+=stream.pos-stream.start
      if(++calls>4*line.length+16) throw Error("Vue window failed to advance")
    }
    return [stream.pos,mustache]
  }
  out.push(["malformed windows",...count(nested,malformed)])
  out.push(["malformed siblings",...count(mode,"<template>{{x</template>".repeat(256))])
  out.push(["visible closing braces",...count(mode,"<template>{{x</template>}}")])
  CodeMirror.defineMode("portable-vue-literal-child",()=>({
    token(stream){stream.skipToEnd();return "leaf"}
  }))
  for(const [name,open,close,content] of [
    ["x-é","x-é","x-É","inside"],["x-é","x-É","x-É","inside"],
    ["x-ς","x-ς","x-Σ","inside"],["x-s","x-S","x-s","before</x-ſ>after"],
    ["x-ß","x-ß","x-ß","before</x-ẞ>after"],["x-𐐨","x-𐐀","x-𐐨","before</x-𐐀>after"],
  ]){
    const custom=CodeMirror.getMode({indentUnit:2},{
      name:"htmlmixed",tags:{[name]:[[null,null,"portable-vue-literal-child"]]}
    }), st=CodeMirror.startState(custom), tokens=[]
    for(const line of ["<"+open+">"+content+"</"+close+"><b>ok</b>","<i>next</i>"]){
      const input=new CodeMirror.StringStream(line)
      let steps=0
      while(!input.eol()){
        input.start=input.pos
        const style=custom.token(input,st)
        if(input.pos>input.start)tokens.push([input.current(),style])
        if(++steps>4*line.length)throw Error("custom tag stalled")
      }
    }
    out.push(["literal tag",tokens.filter(([text,style])=>style==="leaf"||text==="ok"||text==="next")])
  }
  return JSON.stringify(out)
}
