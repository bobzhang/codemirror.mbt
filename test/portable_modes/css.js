ADDON_UPSTREAM.push('mode/css/css.js')
ADDON_CASES.runmode_css = async () => {
  const out = []
  const probes = [
    '@media only screen and (min-width: 1px) {', '  .item:hover, #abc {',
    '\tcolor: #aB12 ; background: url(icon\\)', 'other.svg);', 'font: "x\\', 'y";',
    '  --my-var: -0.3em ! important; font: { size: 3px; }',
    "  $scss: 1; @less: red; &:hover { #{mix} : @{key}; }", '} }',
    "@font-face { src: url('x'); unknown: red; }", '@counter-style ordered { system: cyclic; }',
    '@-webkit-keyframes fade { 3% { opacity: .5; }}', '@component box {a{foo:bar;}}',
    '@-moz-document url-prefix(https://x) {}', "a { background: url(image", "); color: red; }", "z { invalid - }", "color: rgb(0,0,0) /* 𠮷",
    "𠮷*/ // comment", "Kex 😀 \u2028 :--x",
  ].join('\r\n')
  for (const [mime,file] of [['text/css','index'],['text/x-scss','scss'],['text/x-less','less'],['text/x-gss','gss']]) {
    const resp = await fetch('/.repos/codemirror5/mode/css/'+file+'.html')
    const html = new DOMParser().parseFromString(await resp.text(),'text/html')
    out.push(runModeTranscript(mime,html.querySelector('#code').value),runModeTranscript(mime,probes))
    const m=CodeMirror.getMode({tabSize:4,indentUnit:3,highlightNonStandardPropertyKeywords:false},mime)
    out.push([m.name,m.helperType,m.fold,m.lineComment,m.blockCommentStart,m.blockCommentEnd,m.blockCommentContinue,m.electricChars])
    const state=CodeMirror.startState(m,2)
    const walk=(line,st,hidden=0,pos=hidden,start=pos,once=false)=>{
      const s=new CodeMirror.StringStream(line,4)
      s.pos=pos;s.start=start
      s.hideFirstChars(hidden,()=>{
        do {
          const before=s.pos, style=m.token(s,st)
          out.push([s.start,s.pos,style,["x","}",")","{"].map(after=>m.indent(st,after))])
          if(once || s.eol())break
          if(s.pos<=before)throw Error("CSS mode did not advance")
          s.start=s.pos
        } while(!s.eol())
      })
    }
    walk('xx\tbody {',state,2)
    walk('xx\t\tbackground: url(image',state,2)
    const copy=CodeMirror.copyState(m,state)
    walk('xx.svg); }',state,2)
    walk('xx.other); color: red;',copy,2)
    walk('xx}',copy,2)
    for(const [str,start,pos] of [['xx@media',1,2],['😀color',1,2],['a',0,4],['x@media',0,-3]]) {
      walk(str,CodeMirror.startState(m),0,pos,start,true)
    }
  }
  return JSON.stringify(out)
}
