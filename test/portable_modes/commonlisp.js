ADDON_UPSTREAM.push('mode/commonlisp/commonlisp.js')
ADDON_CASES.runmode_commonlisp = async () => {
  const response=await fetch('/.repos/codemirror5/mode/commonlisp/index.html')
  const doc=new DOMParser().parseFromString(await response.text(),'text/html')
  const lines=[
    '(defun foo (x &rest xs)', '\t(with-open-file (f "path")', '\t  (if (nil x) t :ok)))',
    "(le lett let* 12.34 1/2 .2e-3 #b+10 #o77 #xFe #x-fa)",
    '(#(x) #+feature #-feature #12# #2z #:symbol #\\Space |a b| |bad',
    '#| multi','still |# nil ;tail', '"open\\', 'end" (x\\ y [😀])',
  ]
  const out=[runModeTranscript('text/x-common-lisp',doc.querySelector('textarea').value),
    runModeTranscript('commonlisp',lines.join('\r\n'))]
  const m=CodeMirror.getMode({indentUnit:3},'commonlisp')
  out.push([m.lineComment,m.blockCommentStart,m.blockCommentEnd,m.fold,m.closeBrackets])
  function scan(st,line,pos=0,start=pos,hidden=0) {
    const s=new CodeMirror.StringStream(line,4)
    s.start=start;s.pos=pos
    s.hideFirstChars(hidden,()=>{while(!s.eol()){
      const before=s.pos,k=m.token(s,st)
      out.push([s.start,s.pos,k??null,m.indent(st,'')])
      if(s.pos<=before)throw Error('Common Lisp failed to advance')
      s.start=s.pos
    }})
  }
  const st=CodeMirror.startState(m)
  scan(st,'xx\t(',2,2,2)
  const fork=CodeMirror.copyState(m,st)
  scan(st,'  with-example')
  scan(fork,'   arg')
  scan(st,'xx(#|comment',2,2,2)
  scan(st,'\t|# "a')
  scan(st,'😀" x',1,1)
  scan(st,'xnil ',2,1)
  return JSON.stringify(out)
}
