ADDON_UPSTREAM.push("mode/clike/clike.js","mode/php/php.js")
ADDON_CASES.runmode_php = async () => {
  const response=await fetch("/.repos/codemirror5/mode/php/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("application/x-httpd-php",doc.querySelector("textarea").value)]
  for (const mime of ["application/x-httpd-php","application/x-httpd-php-open"]) {
    const m=CodeMirror.getMode({indentUnit:2,tabSize:4},mime), state=CodeMirror.startState(m)
    out.push([m.blockCommentStart,m.blockCommentEnd,m.lineComment])
    function read(st,line) {
      out.push(["indent",m.indent(st,line.trimStart(),line)])
      const s=new CodeMirror.StringStream(line,4)
      let empty=0
      while(!s.eol()) {
        s.start=s.pos
        const style=m.token(s,st)
        out.push([s.pos,s.current(),style,CodeMirror.innerMode(m,st).mode.name])
        empty=s.pos<=s.start?empty+1:0
        if(empty>5) throw Error("PHP did not advance")
      }
    }
    if(mime.endsWith("-open")) read(state,'if ($cond) { ?>')
    read(state,'<a title="a<?php')
    const copy=CodeMirror.copyState(m,state)
    read(copy,'echo "?>"; ?>b">branch</a>')
    read(state,'$x ?>end">😀</a>')
    read(copy,'<script>const s = "<?php echo 2;?>";</script>')
    read(state,'<?php // hi ?>x<?=3?>')
    read(state,"<style>/*<?php $end='</style>'; echo '*/'; ?>a{color:red}</style>")
    read(state,"<script>`<?php $end='</script>'; echo '`'; ?>alert(1)</script>")
    read(state,"<script>")
    read(state,"const result =")
    read(state,"/* x => */<?php echo 0; ?>   y;<?php echo 1; ?>")
    read(state,"</script>")
    if(mime.endsWith("-open")) read(state,'<?php } ?>')
  }
  return JSON.stringify(out)
}
