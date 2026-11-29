ADDON_UPSTREAM.push("mode/erlang/erlang.js")
ADDON_CASES.runmode_erlang = async () => {
  const response=await fetch("/.repos/codemirror5/mode/erlang/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const source=["-spec abc(X) -> atom().","- export([main/0]).","main() ->",
    "\tcase Erlang@Var of", "  X when is_atom(X) -> erlang:put(X, $\\x{2FF});",
    '  Y -> <<"😀",16#aZ, 1.9e-2>>, % note', "  'atom\\'lit' / 14 -> ? MAC, # Person.name", "end.",
    '$\\^A $\\xA9 $\\x{unterminated 4# $𠮷', '"continued', ' still string" true or false',
    "=:= /= /== =/== <- || >>>> -- ;; ,"].join("\r\n")
  const out=[runModeTranscript("text/x-erlang",doc.querySelector("#code").value),runModeTranscript("erlang",source)]
  const mode=CodeMirror.getMode({indentUnit:3},"erlang"),st=CodeMirror.startState(mode)
  function scan(line,state,pos=0,start=pos,hidden=0,once=false){
    const s=new CodeMirror.StringStream(line,4);s.pos=pos;s.start=start
    s.hideFirstChars(hidden,()=>{do{
      const before=s.pos, style=mode.token(s,state)
      out.push([s.start,s.pos,style,...["x","end",")","when",",","|","catch"].map(t=>{const v=mode.indent(state,t);return v===CodeMirror.Pass?"Pass":v})])
      if(once||s.eol())break
      if(s.pos<=before)throw Error("Erlang tokenizer did not advance")
      s.start=s.pos
    }while(!s.eol())})
  }
  scan("xx\tf(X) ->",st,2,2,2)
  scan("xx\tcase X of",st,2,2,2)
  const copy=CodeMirror.copyState(mode,st)
  scan("xx\t foo -> (",st,2,2,2)
  scan("xx\tend.",copy,2,2,2)
  scan("xx\t ) end.",st,2,2,2)
  scan("xput(y)",st,1,0,0,true)
  scan("😀x",st,1,1,0,true)
  return JSON.stringify(out)
}
