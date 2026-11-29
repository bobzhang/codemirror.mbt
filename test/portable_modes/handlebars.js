ADDON_UPSTREAM.push('addon/mode/simple.js','addon/mode/multiplex.js','mode/xml/xml.js',
  'mode/javascript/javascript.js','mode/css/css.js','mode/htmlmixed/htmlmixed.js','mode/handlebars/handlebars.js')
ADDON_CASES.runmode_handlebars=async()=>{
  const source=await(await fetch('/.repos/codemirror5/mode/handlebars/index.html')).text()
  const demo=new DOMParser().parseFromString(source,'text/html').querySelector('textarea').value
  const spec={name:'handlebars',base:'text/html'}
  const mode=CodeMirror.getMode({indentUnit:3},'handlebars-tags')
  const st=CodeMirror.startState(mode),rows=[]
  function line(state,text){
    const stream=new CodeMirror.StringStream(text,4),out=[]
    while(!stream.eol()){
      stream.start=stream.pos
      const style=mode.token(stream,state)
      if(stream.pos<=stream.start)throw Error('Handlebars stalled')
      out.push([stream.pos,style,state.state,(state.stack||[]).slice(),state.indent||null])
    }
    return out
  }
  for(const text of ['{{#if ../../x.y this. trueish 123 v="😀"}}','{{{raw','😀}}} {{!x\u2028y}}',
    '{{!--x','😀--}} {{../..//oops /each}}','{{> part @index}}']){
    rows.push(line(st,text))
  }
  const copy=CodeMirror.copyState(mode,st)
  rows.push(line(st,'{{!x'),line(copy,'{{else}}'))
  const mixed=CodeMirror.multiplexingMode(CodeMirror.getMode({},'text/plain'),
    {open:'<',close:/^\/!/,mode})
  const ms=CodeMirror.startState(mixed),input=new CodeMirror.StringStream('<{{../! true}}')
  const embedded=[]
  while(!input.eol()){
    input.start=input.pos
    const style=mixed.token(input,ms)
    embedded.push([input.pos,style])
  }
  return JSON.stringify([embedded,rows,runModeTranscript('text/x-handlebars-template','{{href value=\'url\'}}'),
    runModeTranscript(spec,demo),runModeTranscript(spec,'<script>\nconst f=x=>{{!c}}y=>y{{!d}};\n</script>'),runModeTranscript(spec,'<script>\nconst result =\n/* x => */{{!a}}   y;{{!b}}\n</script>'),runModeTranscript(spec,"<b title='{{foo}}'>{{#if ok}}😀</b><script>const x={{n}}</script>")])
}
