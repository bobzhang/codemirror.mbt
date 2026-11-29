ADDON_UPSTREAM.push('mode/javascript/javascript.js','mode/css/css.js','mode/ebnf/ebnf.js')
ADDON_CASES.runmode_ebnf = async () => {
  const demo = await (await fetch('/.repos/codemirror5/mode/ebnf/index.html')).text()
  const sample = new DOMParser().parseFromString(demo,'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({bracesMode:'javascript',indentUnit:3},'text/x-ebnf')
  const state=CodeMirror.startState(mode)
  function line(st,text) {
    const out=[], stream=new CodeMirror.StringStream(text,4)
    let stalled=0
    while(!stream.eol()){
      stream.start=stream.pos
      const style=mode.token(stream,st)
      if(stream.pos===stream.start){if(++stalled>3)throw Error('EBNF stalled')}else stalled=0
      out.push([stream.pos,style])
    }
    return out
  }
  const host=document.body.appendChild(document.createElement('div'))
  const cm=CodeMirror(host,{mode:'text/x-ebnf',bracesMode:{name:'javascript'},value:'item: { return 3; }'})
  let inEditor
  try { inEditor=cm.getLineTokens(0,true).map(t=>[t.start,t.end,t.type]) } finally { host.remove() }
  CodeMirror.defineMode('ebnf-changing-start',()=>({
    token(stream){stream.next();stream.start=stream.pos;stream.next();return null}
  }))
  const custom=CodeMirror.getMode({bracesMode:'ebnf-changing-start'},'ebnf')
  const customState=CodeMirror.startState(custom)
  const childStream=new CodeMirror.StringStream('{x')
  const childStyle=custom.token(childStream,customState)
  const afterStream=new CodeMirror.StringStream('rule:')
  const child=[childStyle,childStream.start,childStream.current(),childStream.pos,custom.token(afterStream,customState),afterStream.pos]
  CodeMirror.defineMode('ebnf-array-state',()=>({
    startState(){ return [0] },
    token(stream,st){ const unit=stream.next();return unit==='{'?null:String(++st[0]) }
  }))
  const arrayMode=CodeMirror.getMode({bracesMode:'ebnf-array-state'},'ebnf')
  const original=CodeMirror.startState(arrayMode)
  arrayMode.token(new CodeMirror.StringStream('{'),original)
  const arrayClone=CodeMirror.copyState(arrayMode,original)
  const arrayStyles=[arrayClone,original].map(st=>arrayMode.token(new CodeMirror.StringStream('x'),st))
  const cssOptions={bracesMode:'text/css',highlightNonStandardPropertyKeywords:false}
  const css=CodeMirror.getMode(cssOptions,'ebnf'), cs=CodeMirror.startState(css)
  const cssStream=new CodeMirror.StringStream('{zoom:1}'), cssStyles=[]
  while(!cssStream.eol()){
    cssStream.start=cssStream.pos
    cssStyles.push([css.token(cssStream,cs),cssStream.current()])
  }
  const cssHost=document.body.appendChild(document.createElement('div'))
  const cssEditor=CodeMirror(cssHost,{mode:'ebnf',value:'{zoom:1}',...cssOptions})
  let cssTokens
  try { cssTokens=cssEditor.getLineTokens(0,true).map(t=>[t.string,t.type]) } finally { cssHost.remove() }
  CodeMirror.defineMode('ebnf-one-unit',()=>({token(stream){stream.next();return null}}))
  const unitMode=CodeMirror.getMode({bracesMode:'ebnf-one-unit'},'ebnf')
  const unitState=CodeMirror.startState(unitMode), negative=new CodeMirror.StringStream('{x')
  negative.start=-1
  const firstStyle=unitMode.token(negative,unitState)
  const remainder=new CodeMirror.StringStream('rule:')
  const negativeStart=[firstStyle,negative.start,negative.current(),unitMode.token(remainder,unitState),remainder.pos]
  const cyclic=[];cyclic.push(cyclic)
  const payload=/^allowed$/i
  CodeMirror.defineMode('ebnf-host-options',(options,spec)=>({
    token(stream){
      stream.next()
      return options.indentWithTabs && options.opaqueValue===cyclic &&
        spec.tags.a[0][1]===payload && spec.tags.a[0][1].test('Allowed')?'positive':'error'
    }
  }))
  const foreign={name:'ebnf-host-options',tags:{a:[['key',payload,'javascript']]}}
  const originalOptions={bracesMode:foreign,indentWithTabs:true,opaqueValue:cyclic}
  const fm=CodeMirror.getMode(originalOptions,'ebnf')
  const foreignStyle=fm.token(new CodeMirror.StringStream('{'),CodeMirror.startState(fm))
  const fh=document.body.appendChild(document.createElement('div'))
  const fe=CodeMirror(fh,{...originalOptions,mode:'ebnf',value:'{zoom:1}'})
  let originalStyle, refreshed
  try {
    originalStyle=fe.getLineTokens(0,true)[0].type
    fe.setOption('bracesMode','text/css')
    fe.setOption('mode','ebnf')
    refreshed=fe.getLineTokens(0,true).map(t=>[t.string,t.type])
  } finally {fh.remove()}
  const demoState=CodeMirror.startState(mode)
  const action=line(state,'item: { function f(x) {')
  const copy=CodeMirror.copyState(mode,state)
  return JSON.stringify([negativeStart,foreignStyle,originalStyle,refreshed,arrayStyles,cssStyles,cssTokens,child,inEditor,sample.split(/\r?\n/).map(l=>line(demoState,l)), action,
    line(copy,' return x+1; }'),line(state,' return "}"; }'), line(state,'} ; after: rule'),
    runModeTranscript('text/x-ebnf',[
      "a: [ab] [] [\\w] <<TOKEN>> $2 $$ %name %% %} // old",
      "/* one", "*/ (* x*) returnx call(x) . /^ +", "'😀' \\name /word",
    ].join('\r\n'))])
}
