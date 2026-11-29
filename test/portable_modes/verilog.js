ADDON_UPSTREAM.push('mode/verilog/verilog.js')
ADDON_CASES.runmode_verilog = async () => {
  const doc=new DOMParser().parseFromString(await(await fetch('/.repos/codemirror5/mode/verilog/index.html')).text(),'text/html')
  const tick=String.fromCharCode(96)
  const sv=['module m (input wire a);','  always_ff @(posedge clk) begin',
    "    v <= 16 'sh f?xz + 3.25e-2 + 1e+4;",'    fork f(); join_any',
    '    case (a)',"      2'b10: v = #1.5 $display(v);",'    endcase',
    '  end','endmodule',tick+'ifdef X',tick+'uvm_field_begin',tick+'M (v)',tick+'uvm_field_end',tick+'endif']
  const tlv=['\\TLV','|pipe','   @1','!     $signal = 2;', '   ?$enabled',
    '\tunknown','!oddXYZ','***foo +-$x ..','/* block','ends */ $x', 'm4+name M4_macro',
    '\\SV','module x;','M4_NAME endmodule','\\TLV','   >stage']
  const out=[runModeTranscript('text/x-systemverilog',doc.querySelector('textarea').value),
    runModeTranscript('text/x-tlv',tlv.join('\r\n')),runModeTranscript('verilog',sv.join('\n'))]
  const specs=['text/x-verilog','text/x-tlv',{name:'verilog',dontAlignCalls:true,
    noIndentKeywords:['module','class'], multiLineStrings:true, statementIndentUnit:5,
    compilerDirectivesUseRegularIndentation:true}]
  for(const spec of specs){
    const m=CodeMirror.getMode({indentUnit:3},spec)
    out.push([m.lineComment,m.blockCommentStart,m.blockCommentEnd,m.fold,
      ['}', 'endcase','join_none','endmodule','other'].map(x=>m.electricInput.test(x))])
    let state=CodeMirror.startState(m,3)
    function scan(text,pos=0,start=pos,hidden=0){
      const s=new CodeMirror.StringStream(text,4);s.pos=pos;s.start=start
      s.hideFirstChars(hidden,()=>{while(!s.eol()){
        const before=s.pos,k=m.token(s,state)
        const indent=t=>{const value=m.indent(state,t);return typeof value==='number'?value:null}
        out.push([s.start,s.pos,k??null,...['','}',')','endcase',tick+'else'].map(indent)])
        if(s.pos<=before)throw Error('Verilog failed to advance '+text)
        s.start=s.pos
      }})
    }
    for(const line of spec==='text/x-tlv'?tlv:sv)scan(line)
    scan('     foo( a,',2,2,2)
    const dup=CodeMirror.copyState(m,state);scan('b );');state=dup;scan('😀value )')
    scan('xmodule',2,1);scan('😀val',1)
  }
  // Fractional TLV hierarchy levels predate the port. The MoonBit editor
  // retains its last scope on one-space indentation while pinned JS pops it.
  const tl=CodeMirror.getMode({indentUnit:3},'text/x-tlv'), level=CodeMirror.startState(tl)
  for(const line of ['|p',' x',' >scope']){
    const stream=new CodeMirror.StringStream(line,4)
    while(!stream.eol()){stream.start=stream.pos;tl.token(stream,level)}
  }
  const hint=tl.indent(level,'')
  if(hint!==(location.pathname.endsWith('baseline.html')?1:4))throw Error('TLV fractional indent '+hint)
  return JSON.stringify(out)
}
