ADDON_UPSTREAM.push('mode/jinja2/jinja2.js')
ADDON_CASES.runmode_jinja2=async()=>{
  const src=await(await fetch('/.repos/codemirror5/mode/jinja2/index.html')).text()
  const demo=new DOMParser().parseFromString(src,'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({},'text/jinja2'),st=CodeMirror.startState(mode)
  function line(s,text,origin=0){
    const stream=new CodeMirror.StringStream(text,4),out=[]
    stream.lineStart=origin
    while(!stream.eol()){
      stream.start=stream.pos;const style=mode.token(stream,s)
      if(stream.pos<=stream.start)throw Error('Jinja2 failed to advance')
      out.push([stream.pos,style])
    }return out
  }
  const rows=['#if (',' true)','#','## comment','a{😀b {# x',' #}#} {{- var =3+4.55 -}}',
    '{%- set true -%}','{{-  13 -!5 }}', '#set [',' "😀" ]','{% raw %}'].map(text=>line(st,text))
  line(st,'{{ "unfinished')
  const copy=CodeMirror.copyState(mode,st)
  rows.push(line(copy,'end" }}'),line(st,'still 😀'))
  const rewound=new CodeMirror.StringStream('#if{{x}}'),rewoundState=CodeMirror.startState(mode)
  const rewinds=[3,5,6,0,1].map(pos=>{
    rewound.start=rewound.pos=pos
    const style=mode.token(rewound,rewoundState)
    return [rewound.pos,style]
  })
  return JSON.stringify([rewinds,rows,runModeTranscript('text/jinja2',demo)])
}
