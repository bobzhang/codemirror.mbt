ADDON_UPSTREAM.push("mode/textile/textile.js")
ADDON_CASES.runmode_textile = async () => {
  const response=await fetch("/.repos/codemirror5/mode/textile/index.html")
  const doc=new DOMParser().parseFromString(await response.text(),"text/html")
  const out=[runModeTranscript("text/x-textile",doc.querySelector("textarea").value)]
  const m=CodeMirror.getMode({},"text/x-textile"),s=CodeMirror.startState(m)
  function scan(state,line,from=0) {
    if(!line.length) m.blankLine(state)
    const stream=new CodeMirror.StringStream(line,4)
    stream.lineStart=stream.pos=from
    let retries=0
    while(!stream.eol()) {
      stream.start=stream.pos
      const style=m.token(stream,state)
      out.push([stream.current(),style,stream.pos])
      retries=stream.pos===stream.start?retries+1:0
      if(retries>3) throw Error("Textile did not advance")
    }
  }
  scan(s,"ordinary paragraph")
  scan(s,"xxh2(foo). Header *bold*.",2)
  scan(s,"bc.. code")
  const copy=CodeMirror.copyState(m,s)
  scan(copy,"")
  scan(copy,"continued")
  scan(copy,"p. done")
  scan(s,"")
  scan(s,"still code")
  scan(copy,"h2((xx). title")
  scan(copy,"|_. head | /2. content |")
  scan(copy,"- term := definition")
  scan(copy,"<a>x</a><b>ok</a>")
  scan(copy,'"Docs":https://example !img(alt)!:link 😀')
  scan(copy,"h2)(class).. Chapter")
  scan(copy,"")
  scan(copy,"continued")
  scan(copy,"|)(.red). body|")
  scan(copy,"@alice @bob @carol")
  scan(copy,"!img(((title)! *em*")
  scan(copy,"@ab@c")
  scan(copy,"@ab@")
  scan(copy,"!x(a! !x(a! !img(title\u2028body)!")
  return JSON.stringify(out)
}
