ADDON_UPSTREAM.push("mode/mumps/mumps.js")
ADDON_CASES.runmode_mumps = async () => {
  const response = await fetch("/.repos/codemirror5/mode/mumps/index.html")
  const doc = new DOMParser().parseFromString(await response.text(), "text/html")
  return runModeTranscript("text/x-mumps", doc.querySelector("#code").value +
    '\r\nlabel(x) SET:ok v=$LENGTH("😀")\n  W [] (] _ ;𠮷\n')
}
