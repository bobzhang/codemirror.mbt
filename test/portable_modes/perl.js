ADDON_UPSTREAM.push('mode/perl/perl.js')
ADDON_CASES.runmode_perl = async () => {
  const src = await (await fetch('/.repos/codemirror5/mode/perl/index.html')).text()
  const demo = new DOMParser().parseFromString(src,'text/html').querySelector('textarea').value
  const mode=CodeMirror.getMode({},'perl'), state=CodeMirror.startState(mode)
  function line(st,text,origin=0) {
    const stream=new CodeMirror.StringStream(text,4), tokens=[]
    stream.pos=stream.lineStart=origin
    while(!stream.eol()){
      stream.start=stream.pos
      const style=mode.token(stream,st)
      if(stream.pos<=stream.start)throw Error('Perl stalled')
      tokens.push([stream.pos,style])
    }
    return tokens
  }
  const rows=[line(state,'my $x = qq{open')]
  const copy=CodeMirror.copyState(mode,state)
  rows.push(line(copy,'😀} / 2'),line(state,'still open'),line(state,'close}'))
  for(const text of ['print <<EOF;', '😀 EOF','EOF','$_ =~ /a\\/b/is; s/x/y/ge;', '=item x','=cut','__END__','😀end'])rows.push(line(state,text))
  return JSON.stringify([rows,runModeTranscript('text/x-perl',demo),
    runModeTranscript('perl','-1 -2.3e+4 0xF_ .25 1_2.5 1. -3. 0B10\n$x->{name} $^W $$ $1 ${10} @arr %ENV; print q(foo); tr/x/y/;'),
    runModeTranscript('perl',"print <<'STOP';\n😀\nSTOP\nqw(x y); m{x}gi; $s =~ /x/gi; /; __C__")])
}
