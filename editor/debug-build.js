const build = new URLSearchParams(location.search).has("workspace")
  ? "../../_build/js/debug/build/bobzhang/codemirror"
  : "../_build/js/debug/build"
loadCodeMirrorDebug(build)
