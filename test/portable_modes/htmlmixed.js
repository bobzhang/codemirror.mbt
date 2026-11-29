ADDON_UPSTREAM.push('mode/xml/xml.js','mode/javascript/javascript.js','mode/css/css.js','mode/htmlmixed/htmlmixed.js')
ADDON_CASES.runmode_htmlmixed = async () => {
  const demo = await (await fetch('/.repos/codemirror5/mode/htmlmixed/index.html')).text()
  const sample = new DOMParser().parseFromString(demo,'text/html').querySelector('textarea').value
  const spec = {name:'htmlmixed', tags:{'x|y':[[null,null,'javascript']],custom:[['role',/code/i,'javascript'],[null,null,'text/plain']]},
    scriptTypes:[{matches:/json/i,mode:'application/json'}]}
  const mode=CodeMirror.getMode({indentUnit:3},spec), state=CodeMirror.startState(mode)
  const line=(st,source)=>{
    const stream=new CodeMirror.StringStream(source,4), out=[]
    let stalls=0
    while(!stream.eol()){
      stream.start=stream.pos
      const style=mode.token(stream,st)
      if(stream.start===stream.pos){if(++stalls>4)throw Error('HTMLMixed failed to advance')}
      else stalls=0
      const inner=CodeMirror.innerMode(mode,st)
      const indent=mode.indent(st,'next','next'),close=mode.indent(st,' </x>',' </x>')
      out.push([stream.pos,style,inner.mode.name,indent===CodeMirror.Pass?'pass':indent,
        close===CodeMirror.Pass?'pass':close,st.inTag])
    }
    return out
  }
  const afterEol=CodeMirror.startState(mode)
  line(afterEol,'<style>')
  const invalid=new CodeMirror.StringStream('x<',4)
  invalid.pos=3
  const rewound=[mode.token(invalid,afterEol),invalid.pos]
  const head=line(state,'\t<div><SCRIPT type=')
  const copy=CodeMirror.copyState(mode,state)
  const ext=[
    head,line(copy,'"application/json">{"n": 12}</script>'),line(state,'"invented">plain 😀</sCrIpT >'),
    line(copy,'<custom role="code">const x="<'),line(copy,'/custom>still in a string";</custom>'),
    line(copy,'<x|y>let n=1;</x|y>'),
    line(state,'<style>p { color: red }</style><script/>alt</script>'),
  ]
  const mixed='<script lang="babel" type="bogus">const x="😀<\/script>";</script>' +
    '<style type="text/x-css">.a { color:green }</style>' +
    '<script type="application/json">{"ok":true}</script><p>é😀</p>'
  return JSON.stringify([rewound,ext,runModeTranscript('text/html',sample),runModeTranscript('htmlmixed',mixed),
    runModeTranscript('htmlmixed','<script>-->x()</script><script>async /*</script>*/ f'),
    runModeTranscript(spec,'<custom role="code">function f(){return 1}</custom>')])
}
