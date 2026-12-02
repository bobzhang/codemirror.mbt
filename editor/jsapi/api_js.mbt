// GENERATED from api.js by gen.py. Do not edit.

///|
extern "js" fn install_api(bridge : @js.JsVal) -> @js.JsVal =
  #|// JavaScript-facing CodeMirror 5 API, implemented on top of the MoonBit
  #|// core. `B` is the bridge object of MoonBit functions; this function
  #|// returns `J`, the helpers MoonBit uses to build JavaScript values.
  #|(B) => {
  #|  "use strict"
  #|  const J = {}
  #|
  #|  // ---- Positions and ranges ------------------------------------------------
  #|  function Pos(line, ch, sticky = null) {
  #|    if (!(this instanceof Pos)) return new Pos(line, ch, sticky)
  #|    this.line = line
  #|    this.ch = ch
  #|    this.sticky = sticky
  #|  }
  #|  function cmpPos(a, b) { return a.line - b.line || a.ch - b.ch }
  #|  function minPos(a, b) { return cmpPos(a, b) < 0 ? a : b }
  #|  function maxPos(a, b) { return cmpPos(a, b) < 0 ? b : a }
  #|  class Range {
  #|    constructor(anchor, head) { this.anchor = anchor; this.head = head }
  #|    from() { return minPos(this.anchor, this.head) }
  #|    to() { return maxPos(this.anchor, this.head) }
  #|    empty() { return this.head.line == this.anchor.line && this.head.ch == this.anchor.ch }
  #|  }
  #|  const Pass = {toString: function() { return "CodeMirror.Pass" }}
  #|  const Init = {toString: function() { return "CodeMirror.Init" }}
  #|  J.Pos = (line, ch, sticky) => new Pos(line, ch, sticky)
  #|  J.Range = (a, h) => new Range(a, h)
  #|  J.Pass = Pass
  #|
  #|  // ---- Generic events ---------------------------------------------------------
  #|  const noHandlers = []
  #|  function getHandlers(emitter, type) {
  #|    return emitter._handlers && emitter._handlers[type] || noHandlers
  #|  }
  #|  function on(emitter, type, f) {
  #|    if (emitter.__mbKind) return emitter.on(type, f)
  #|    if (emitter.addEventListener) emitter.addEventListener(type, f, false)
  #|    else {
  #|      let map = emitter._handlers || (emitter._handlers = {})
  #|      map[type] = (map[type] || noHandlers).concat(f)
  #|    }
  #|  }
  #|  function off(emitter, type, f) {
  #|    if (emitter.__mbKind) return emitter.off(type, f)
  #|    if (emitter.removeEventListener) emitter.removeEventListener(type, f, false)
  #|    else {
  #|      let map = emitter._handlers, arr = map && map[type]
  #|      if (arr) {
  #|        let index = arr.indexOf(f)
  #|        if (index > -1) map[type] = arr.slice(0, index).concat(arr.slice(index + 1))
  #|      }
  #|    }
  #|  }
  #|  function signal(emitter, type, ...args) {
  #|    let handlers = getHandlers(emitter, type)
  #|    if (!handlers.length) return
  #|    for (let i = 0; i < handlers.length; ++i) handlers[i].apply(null, args)
  #|  }
  #|  function hasHandler(emitter, type) { return getHandlers(emitter, type).length > 0 }
  #|  function signalDOMEvent(cm, e, override) {
  #|    if (typeof e == "string")
  #|      e = {type: e, preventDefault: function() { this.defaultPrevented = true }}
  #|    signal(cm, override || e.type, cm, e)
  #|    return e_defaultPrevented(e) || e.codemirrorIgnore
  #|  }
  #|  function e_preventDefault(e) { if (e.preventDefault) e.preventDefault(); else e.returnValue = false }
  #|  function e_stopPropagation(e) { if (e.stopPropagation) e.stopPropagation(); else e.cancelBubble = true }
  #|  function e_defaultPrevented(e) { return e.defaultPrevented != null ? e.defaultPrevented : e.returnValue == false }
  #|  function e_stop(e) { e_preventDefault(e); e_stopPropagation(e) }
  #|  // Mixin for wrappers of MoonBit objects: JS handlers are stored here, and a
  #|  // single MoonBit-side dispatcher is registered per event type.
  #|  function mbEvents(proto, kind) {
  #|    proto.__mbKind = kind
  #|    proto.on = function(type, f) {
  #|      let map = this._handlers || (this._handlers = {})
  #|      let had = (map[type] || noHandlers).length > 0
  #|      map[type] = (map[type] || noHandlers).concat(f)
  #|      if (!had) B.listen(kind, this.__mb, type)
  #|    }
  #|    proto.off = function(type, f) {
  #|      let map = this._handlers, arr = map && map[type]
  #|      if (!arr) return
  #|      let index = arr.indexOf(f)
  #|      if (index < 0) return
  #|      map[type] = arr.slice(0, index).concat(arr.slice(index + 1))
  #|      if (!map[type].length) B.unlisten(kind, this.__mb, type)
  #|    }
  #|  }
  #|  J.dispatch = (wrapper, type, args) => {
  #|    let handlers = getHandlers(wrapper, type)
  #|    for (let i = 0; i < handlers.length; ++i) handlers[i].apply(null, args)
  #|  }
  #|  J.hasJsHandler = (wrapper, type) => hasHandler(wrapper, type)
  #|
  #|  // ---- Wrappers --------------------------------------------------------------
  #|  function hide(obj, key, val) {
  #|    Object.defineProperty(obj, key, {value: val, writable: true, configurable: true, enumerable: false})
  #|    return val
  #|  }
  #|  function wrapOnce(mb, Ctor) {
  #|    if (mb == null) return null
  #|    return mb.__js || hide(mb, "__js", new Ctor(mb))
  #|  }
  #|  class LineHandle {
  #|    constructor(mb) { hide(this, "__mb", mb) }
  #|    get text() { return B.lineText(this.__mb) }
  #|    get height() { return B.lineHeight(this.__mb) }
  #|    get parent() { return B.lineNo(this.__mb) == null ? null : true }
  #|    get markedSpans() { return B.lineSpans(this.__mb) }
  #|    get widgets() { return B.lineWidgets(this.__mb) }
  #|    get gutterMarkers() { return B.lineGutterMarkers(this.__mb) }
  #|    get textClass() { return B.lineClass(this.__mb, "text") }
  #|    get bgClass() { return B.lineClass(this.__mb, "background") }
  #|    get wrapClass() { return B.lineClass(this.__mb, "wrap") }
  #|    get gutterClass() { return B.lineClass(this.__mb, "gutter") }
  #|    get stateAfter() { return B.lineStateAfter(this.__mb) }
  #|    get styles() { return B.lineStyles(this.__mb) }
  #|    lineNo() { return B.lineNo(this.__mb) }
  #|  }
  #|  mbEvents(LineHandle.prototype, "line")
  #|  J.wrapLine = mb => wrapOnce(mb, LineHandle)
  #|
  #|  class TextMarker {
  #|    constructor(mb) { hide(this, "__mb", mb) }
  #|    get type() { return B.markerType(this.__mb) }
  #|    get id() { return B.markerId(this.__mb) }
  #|    get lines() { return B.markerLines(this.__mb) }
  #|    get doc() { return J.wrapDoc(B.markerDoc(this.__mb)) }
  #|    get explicitlyCleared() { return B.markerCleared(this.__mb) }
  #|    get parent() { return J.wrapMarker(B.markerParent(this.__mb)) }
  #|    get markers() { return B.markerSubs(this.__mb) }
  #|    get primary() { return J.wrapMarker(B.markerPrimary(this.__mb)) }
  #|    get widgetNode() { return B.markerOpt(this.__mb, "widgetNode") }
  #|    get replacedWith() { return B.markerOpt(this.__mb, "replacedWith") }
  #|    get height() { return B.markerOpt(this.__mb, "height") }
  #|    clear() { B.markerClear(this.__mb) }
  #|    find(side, lineObj) { return B.markerFind(this.__mb, side == null ? null : side, !!lineObj) }
  #|    changed() { B.markerChanged(this.__mb) }
  #|  }
  #|  for (const opt of ["className", "css", "startStyle", "endStyle", "title", "attributes",
  #|                     "inclusiveLeft", "inclusiveRight", "selectLeft", "selectRight", "atomic",
  #|                     "collapsed", "clearOnEnter", "clearWhenEmpty", "handleMouseEvents",
  #|                     "readOnly", "addToHistory", "shared", "insertLeft"])
  #|    Object.defineProperty(TextMarker.prototype, opt, {
  #|      get() { return B.markerOpt(this.__mb, opt) },
  #|      configurable: true
  #|    })
  #|  mbEvents(TextMarker.prototype, "marker")
  #|  J.wrapMarker = mb => wrapOnce(mb, TextMarker)
  #|
  #|  class LineWidget {
  #|    constructor(mb) { hide(this, "__mb", mb) }
  #|    get node() { return B.widgetNode(this.__mb) }
  #|    get line() { return J.wrapLine(B.widgetLine(this.__mb)) }
  #|    get height() { return B.widgetHeight(this.__mb) }
  #|    get doc() { return J.wrapDoc(B.widgetDoc(this.__mb)) }
  #|    clear() { B.widgetClear(this.__mb) }
  #|    changed() { B.widgetChanged(this.__mb) }
  #|  }
  #|  for (const opt of ["coverGutter", "noHScroll", "above", "handleMouseEvents", "insertAt", "className"])
  #|    Object.defineProperty(LineWidget.prototype, opt, {
  #|      get() { return B.widgetOpt(this.__mb, opt) }, configurable: true
  #|    })
  #|  mbEvents(LineWidget.prototype, "widget")
  #|  J.wrapWidget = mb => wrapOnce(mb, LineWidget)
  #|
  #|  // ---- Doc -------------------------------------------------------------------------
  #|  function Doc(text, mode, firstLine, lineSep, direction) {
  #|    if (!(this instanceof Doc)) return new Doc(text, mode, firstLine, lineSep, direction)
  #|    if (Array.isArray(text)) text = text.join(lineSep || "\n")
  #|    this._modeOption = mode
  #|    hide(this, "__mb", B.newDoc(String(text == null ? "" : text), mode == null ? null : mode,
  #|                         firstLine == null ? 0 : firstLine, lineSep == null ? null : lineSep,
  #|                         direction == "rtl" ? "rtl" : "ltr"))
  #|    hide(this.__mb, "__js", this)
  #|  }
  #|  J.wrapDoc = mb => {
  #|    if (mb == null) return null
  #|    if (mb.__js) return mb.__js
  #|    let d = Object.create(Doc.prototype)
  #|    hide(d, "__mb", mb)
  #|    hide(mb, "__js", d)
  #|    return d
  #|  }
  #|  const docMethods = {
  #|    iter(from, to, op) {
  #|      if (op) B.docIter(this.__mb, from, to, op)
  #|      else B.docIter(this.__mb, null, null, from)
  #|    },
  #|    getValue(lineSep) {
  #|      let lines = B.docLines(this.__mb)
  #|      if (lineSep === false) return lines
  #|      return lines.join(lineSep || this.lineSeparator())
  #|    },
  #|    setValue(code) { B.docSetValue(this.__mb, String(code)) },
  #|    replaceRange(code, from, to, origin) {
  #|      if (Array.isArray(code)) code = code.join(this.lineSeparator())
  #|      B.docReplaceRange(this.__mb, String(code), from, to || null, origin == null ? null : origin)
  #|    },
  #|    getRange(from, to, lineSep) {
  #|      let lines = B.docGetRange(this.__mb, from, to)
  #|      if (lineSep === false) return lines
  #|      if (lineSep === '') return lines.join('')
  #|      return lines.join(lineSep || this.lineSeparator())
  #|    },
  #|    getLine(line) { return B.docGetLine(this.__mb, line) },
  #|    getLineHandle(line) { return B.docGetLineHandle(this.__mb, line) },
  #|    getLineNumber(line) { return line && line.__mb ? B.lineNo(line.__mb) : null },
  #|    getLineHandleVisualStart(line) {
  #|      return B.docVisualStart(this.__mb, typeof line == "number" ? line : null, typeof line == "number" ? null : line.__mb)
  #|    },
  #|    lineCount() { return B.docLineCount(this.__mb) },
  #|    firstLine() { return B.docFirst(this.__mb) },
  #|    lastLine() { return B.docFirst(this.__mb) + B.docLineCount(this.__mb) - 1 },
  #|    clipPos(pos) { return B.docClipPos(this.__mb, pos) },
  #|    getCursor(start) {
  #|      let which = start == null || start == "head" ? "head" : start == "anchor" ? "anchor"
  #|        : (start == "end" || start == "to" || start === false) ? "to" : "from"
  #|      return B.docGetCursor(this.__mb, which)
  #|    },
  #|    listSelections() { return B.docListSelections(this.__mb) },
  #|    somethingSelected() { return B.docSomethingSelected(this.__mb) },
  #|    setCursor(line, ch, options) {
  #|      let pos = typeof line == "number" ? Pos(line, ch || 0) : line
  #|      B.docSetSelection(this.__mb, pos, pos, options || null)
  #|    },
  #|    setSelection(anchor, head, options) {
  #|      B.docSetSelection(this.__mb, anchor, head || anchor, options || null)
  #|    },
  #|    extendSelection(head, other, options) {
  #|      B.docExtendSelection(this.__mb, head, other || null, options || null)
  #|    },
  #|    extendSelections(heads, options) { B.docExtendSelections(this.__mb, heads, options || null) },
  #|    extendSelectionsBy(f, options) {
  #|      B.docExtendSelections(this.__mb, this.listSelections().map(f), options || null)
  #|    },
  #|    setSelections(ranges, primary, options) {
  #|      if (!ranges.length) return
  #|      B.docSetSelections(this.__mb, ranges.map(r => [r.anchor, r.head || r.anchor]),
  #|                         primary == null ? null : primary, options || null)
  #|    },
  #|    addSelection(anchor, head, options) {
  #|      B.docAddSelection(this.__mb, anchor, head || anchor, options || null)
  #|    },
  #|    getSelection(lineSep) {
  #|      let lines = B.docGetSelectionLines(this.__mb)
  #|      if (lineSep === false) return lines
  #|      return lines.join(lineSep || this.lineSeparator())
  #|    },
  #|    getSelections(lineSep) {
  #|      let parts = B.docGetSelectionsLines(this.__mb)
  #|      if (lineSep === false) return parts
  #|      return parts.map(p => p.join(lineSep || this.lineSeparator()))
  #|    },
  #|    replaceSelection(code, collapse, origin) {
  #|      let dup = []
  #|      for (let i = 0; i < this.listSelections().length; i++) dup[i] = code
  #|      this.replaceSelections(dup, collapse, origin || "+input")
  #|    },
  #|    replaceSelections(code, collapse, origin) {
  #|      B.docReplaceSelections(this.__mb, code.map(c => Array.isArray(c) ? c.join(this.lineSeparator()) : String(c)),
  #|                             collapse == null ? null : collapse, origin == null ? null : origin)
  #|    },
  #|    undo() { B.docUndo(this.__mb, "undo", false) },
  #|    redo() { B.docUndo(this.__mb, "redo", false) },
  #|    undoSelection() { B.docUndo(this.__mb, "undo", true) },
  #|    redoSelection() { B.docUndo(this.__mb, "redo", true) },
  #|    setExtending(val) { B.docSetExtending(this.__mb, !!val) },
  #|    getExtending() { return B.docGetExtending(this.__mb) },
  #|    historySize() { return B.docHistorySize(this.__mb) },
  #|    clearHistory() { B.docClearHistory(this.__mb) },
  #|    markClean() { B.docMarkClean(this.__mb) },
  #|    changeGeneration(forceSplit) { return B.docChangeGeneration(this.__mb, !!forceSplit) },
  #|    isClean(gen) { return B.docIsClean(this.__mb, gen == null ? null : gen) },
  #|    getHistory() { return B.docGetHistory(this.__mb) },
  #|    setHistory(hist) { B.docSetHistory(this.__mb, hist) },
  #|    setGutterMarker(line, gutterID, value) {
  #|      return B.docSetGutterMarker(this.__mb, typeof line == "number" ? line : null,
  #|                                  typeof line == "number" ? null : line.__mb, gutterID, value || null)
  #|    },
  #|    clearGutter(gutterID) { B.docClearGutter(this.__mb, gutterID) },
  #|    lineInfo(line) {
  #|      return B.docLineInfo(this.__mb, typeof line == "number" ? line : null, typeof line == "number" ? null : line.__mb)
  #|    },
  #|    addLineClass(handle, where, cls) {
  #|      return B.docLineClass(this.__mb, true, typeof handle == "number" ? handle : null,
  #|                            typeof handle == "number" ? null : handle.__mb, where, cls)
  #|    },
  #|    removeLineClass(handle, where, cls) {
  #|      return B.docLineClass(this.__mb, false, typeof handle == "number" ? handle : null,
  #|                            typeof handle == "number" ? null : handle.__mb, where, cls == null ? null : cls)
  #|    },
  #|    addLineWidget(handle, node, options) {
  #|      let w = B.docAddLineWidget(this.__mb, typeof handle == "number" ? handle : null,
  #|                                 typeof handle == "number" ? null : handle.__mb, node, options || {})
  #|      // Like CodeMirror's copyObj: custom option properties end up on the widget.
  #|      if (options) for (let k in options)
  #|        if (!(k in LineWidget.prototype) && !(k in w)) w[k] = options[k]
  #|      return w
  #|    },
  #|    removeLineWidget(widget) { widget.clear() },
  #|    markText(from, to, options) {
  #|      let m = B.docMarkText(this.__mb, from, to, options || {}, options && options.type || "range")
  #|      // Like CodeMirror's copyObj: custom option properties end up on the marker.
  #|      if (options) for (let k in options)
  #|        if (!(k in TextMarker.prototype) && !(k in m)) m[k] = options[k]
  #|      return m
  #|    },
  #|    setBookmark(pos, options) {
  #|      let realOpts = {replacedWith: options && (options.nodeType == null ? options.widget : options),
  #|                      insertLeft: options && options.insertLeft,
  #|                      clearWhenEmpty: false, shared: options && options.shared,
  #|                      handleMouseEvents: options && options.handleMouseEvents}
  #|      return B.docMarkText(this.__mb, pos, pos, realOpts, "bookmark")
  #|    },
  #|    findMarksAt(pos) { return B.docFindMarksAt(this.__mb, pos) },
  #|    findMarks(from, to, filter) { return B.docFindMarks(this.__mb, from, to, filter || null) },
  #|    getAllMarks() { return B.docGetAllMarks(this.__mb) },
  #|    posFromIndex(off) { return B.docPosFromIndex(this.__mb, off) },
  #|    indexFromPos(coords) { return B.docIndexFromPos(this.__mb, coords) },
  #|    copy(copyHistory) {
  #|      let d = J.wrapDoc(B.docCopy(this.__mb, !!copyHistory))
  #|      d._modeOption = this.modeOption
  #|      return d
  #|    },
  #|    linkedDoc(options) {
  #|      let d = J.wrapDoc(B.docLinkedDoc(this.__mb, options || {}))
  #|      d._modeOption = options && options.mode || this.modeOption
  #|      return d
  #|    },
  #|    unlinkDoc(other) {
  #|      if (other instanceof CodeMirror) other = other.doc
  #|      B.docUnlinkDoc(this.__mb, other.__mb)
  #|    },
  #|    iterLinkedDocs(f) { B.docIterLinked(this.__mb, f) },
  #|    getMode() { return B.docGetMode(this.__mb) },
  #|    getEditor() { return B.docGetEditor(this.__mb) },
  #|    splitLines(str) { return B.docSplitLines(this.__mb, str) },
  #|    lineSeparator() { return B.docLineSeparator(this.__mb) },
  #|    setDirection(dir) { B.docSetDirection(this.__mb, dir) }
  #|  }
  #|  docMethods.eachLine = docMethods.iter
  #|  Object.assign(Doc.prototype, docMethods)
  #|  Object.defineProperty(Doc.prototype, "modeOption", {
  #|    get() { return this._modeOption !== undefined ? this._modeOption : B.docProp(this.__mb, "modeOption") },
  #|    set(v) { this._modeOption = v },
  #|    configurable: true
  #|  })
  #|  for (const prop of ["first", "size", "height", "scrollTop", "scrollLeft", "cantEdit", "id", "direction",
  #|                      "mode", "lineSep", "cleanGeneration", "extend", "history", "sel", "linked", "cm"])
  #|    Object.defineProperty(Doc.prototype, prop, {
  #|      get() { return B.docProp(this.__mb, prop) }, configurable: true
  #|    })
  #|  mbEvents(Doc.prototype, "doc")
  #|
  #|  // ---- CodeMirror ----------------------------------------------------------------------
  #|  const defaults = {}
  #|  const optionHandlers = {}
  #|  const coreOptions = new Set(B.coreOptionNames())
  #|  for (const name of coreOptions) defaults[name] = B.defaultOption(name)
  #|  defaults.mode = null
  #|  defaults.extraKeys = null
  #|  defaults.configureMouse = null
  #|  defaults.lineNumberFormatter = i => i
  #|  defaults.specialCharPlaceholder = B.defaultSpecialCharPlaceholder
  #|  let pendingWrapper = null
  #|  // Options whose JS value is kept as given (not normalized by the core).
  #|  const jsMirrored = new Set(["mode", "extraKeys", "lineNumberFormatter", "specialCharPlaceholder",
  #|                              "configureMouse", "specialChars", "gutters", "phrases"])
  #|  // Addon options keep their JS value too (the core gets a JSON copy).
  #|  for (const name of B.extOptionNames()) jsMirrored.add(name)
  #|  const initHooks = []
  #|
  #|  function CodeMirror(place, options) {
  #|    if (!(this instanceof CodeMirror)) return new CodeMirror(place, options)
  #|    options = options ? Object.assign({}, options) : {}
  #|    for (const k in defaults) if (!(k in options)) options[k] = defaults[k]
  #|    this.options = options
  #|    this.state = {}
  #|    let placeFn = place == null ? null
  #|      : place.appendChild ? (n => place.appendChild(n)) : place
  #|    let value = options.value
  #|    pendingWrapper = this
  #|    try {
  #|      hide(this, "__mb", B.create(placeFn, options, value instanceof Doc ? value.__mb : null))
  #|    } finally { pendingWrapper = null }
  #|  }
  #|  // Called by MoonBit from an init hook, inside the constructor's operation.
  #|  J.initEditor = (mb) => {
  #|    let cm = pendingWrapper
  #|    if (!cm) return
  #|    hide(cm, "__mb", mb)
  #|    hide(mb, "__js", cm)
  #|    cm.display.wrapper.CodeMirror = cm
  #|    if (cm.options.value instanceof Doc) cm.options.mode = cm.options.value.modeOption
  #|    else cm.doc._modeOption = cm.options.mode
  #|    for (const name in optionHandlers)
  #|      if (!coreOptions.has(name)) optionHandlers[name](cm, cm.options[name], Init)
  #|    for (let i = 0; i < initHooks.length; ++i) initHooks[i](cm)
  #|  }
  #|  J.wrapEditor = mb => mb == null ? null : mb.__js || null
  #|
  #|  CodeMirror.defaults = defaults
  #|  CodeMirror.optionHandlers = optionHandlers
  #|  CodeMirror.Init = Init
  #|  CodeMirror.Pass = Pass
  #|  CodeMirror.Pos = Pos
  #|  CodeMirror.cmpPos = cmpPos
  #|  CodeMirror.Range = Range
  #|  CodeMirror.Doc = Doc
  #|  CodeMirror.TextMarker = TextMarker
  #|  CodeMirror.LineWidget = LineWidget
  #|  CodeMirror.version = "5.65.21"
  #|  CodeMirror.on = on
  #|  CodeMirror.off = off
  #|  CodeMirror.signal = signal
  #|  CodeMirror.e_preventDefault = e_preventDefault
  #|  CodeMirror.e_stopPropagation = e_stopPropagation
  #|  CodeMirror.e_stop = e_stop
  #|  CodeMirror.signalDOMEvent = signalDOMEvent
  #|  CodeMirror.defineInitHook = f => initHooks.push(f)
  #|  CodeMirror.defineOption = function(name, deflt, handle, notOnInit) {
  #|    defaults[name] = deflt
  #|    if (handle) optionHandlers[name] =
  #|      notOnInit ? (cm, val, old) => { if (old != Init) handle(cm, val, old) } : handle
  #|  }
  #|  CodeMirror.defineExtension = (name, func) => { CodeMirror.prototype[name] = func }
  #|  CodeMirror.defineDocExtension = (name, func) => { Doc.prototype[name] = func }
  #|
  #|  const cmProto = {
  #|    constructor: CodeMirror,
  #|    get doc() { return J.wrapDoc(B.cmDoc(this.__mb)) },
  #|    get display() {
  #|      return this._display || (this._display = B.cmDisplay(this.__mb))
  #|    },
  #|    get curOp() { return B.cmCurOp(this.__mb) },
  #|    focus() { B.cmFocus(this.__mb) },
  #|    setOption(option, value) {
  #|      let options = this.options, old = options[option]
  #|      if (options[option] == value && option != "mode") return
  #|      options[option] = value
  #|      if (option == "mode") this.doc._modeOption = value
  #|      if (coreOptions.has(option) || option == "extraKeys" || option == "lineNumberFormatter" ||
  #|          option == "specialCharPlaceholder" || option == "configureMouse") {
  #|        B.cmSetOption(this.__mb, option, value)
  #|      } else if (optionHandlers.hasOwnProperty(option)) {
  #|        this.operation(() => optionHandlers[option](this, value, old))
  #|      }
  #|      signal(this, "optionChange", this, option)
  #|    },
  #|    getOption(option) {
  #|      if (option == "value") return this.getValue()
  #|      if (coreOptions.has(option) && !jsMirrored.has(option)) return B.cmGetOption(this.__mb, option)
  #|      return this.options[option]
  #|    },
  #|    getDoc() { return this.doc },
  #|    addKeyMap(map, bottom) { B.cmAddKeyMap(this.__mb, typeof map == "string" ? keyMap[map] : map, !!bottom) },
  #|    removeKeyMap(map) { return B.cmRemoveKeyMap(this.__mb, map) },
  #|    addOverlay(spec, options) {
  #|      let mode = spec.token ? spec : CodeMirror.getMode(this.options, spec)
  #|      if (mode.startState) throw new Error("Overlays may not be stateful.")
  #|      B.cmAddOverlay(this.__mb, mode, spec, !!(options && options.opaque), (options && options.priority) || 0)
  #|    },
  #|    removeOverlay(spec) { B.cmRemoveOverlay(this.__mb, spec) },
  #|    indentLine(n, dir, aggressive) {
  #|      if (typeof dir != "string" && typeof dir != "number") {
  #|        if (dir == null) dir = this.options.smartIndent ? "smart" : "prev"
  #|        else dir = dir ? "add" : "subtract"
  #|      }
  #|      B.cmIndentLine(this.__mb, n, dir, !!aggressive)
  #|    },
  #|    indentSelection(how) {
  #|      // Upstream compares a request with the names loosely (==), so an object
  #|      // such as a boxed string or ["add"] can name one.
  #|      if (how != null && typeof how == "object")
  #|        for (const name of ["smart", "prev", "add", "subtract"]) if (how == name) { how = name; break }
  #|      B.cmIndentSelection(this.__mb, how)
  #|    },
  #|    getTokenAt(pos, precise) { return B.cmGetTokenAt(this.__mb, pos, !!precise) },
  #|    getLineTokens(line, precise) { return B.cmGetLineTokens(this.__mb, line, !!precise) },
  #|    getTokenTypeAt(pos) { return B.cmGetTokenTypeAt(this.__mb, pos) },
  #|    getModeAt(pos) { return B.cmGetModeAt(this.__mb, pos) },
  #|    getHelper(pos, type) { return this.getHelpers(pos, type)[0] },
  #|    getHelpers(pos, type) { return B.cmGetHelpers(this.__mb, pos, type) },
  #|    getStateAfter(line, precise) { return B.cmGetStateAfter(this.__mb, line == null ? null : line, !!precise) },
  #|    cursorCoords(start, mode) {
  #|      let which = start == null ? 0 : typeof start == "object" ? 3 : start ? 1 : 2
  #|      return B.cmCursorCoords(this.__mb, which, typeof start == "object" ? start : null, mode || "page")
  #|    },
  #|    charCoords(pos, mode) { return B.cmCharCoords(this.__mb, pos, mode || "page") },
  #|    coordsChar(coords, mode) { return B.cmCoordsChar(this.__mb, coords.left, coords.top, mode || "page") },
  #|    lineAtHeight(height, mode) { return B.cmLineAtHeight(this.__mb, height, mode || "page") },
  #|    heightAtLine(line, mode, includeWidgets) {
  #|      return B.cmHeightAtLine(this.__mb, typeof line == "number" ? line : null,
  #|                              typeof line == "number" ? null : line.__mb, mode || "page", !!includeWidgets)
  #|    },
  #|    defaultTextHeight() { return B.cmDefaultTextHeight(this.__mb) },
  #|    defaultCharWidth() { return B.cmDefaultCharWidth(this.__mb) },
  #|    getViewport() { return B.cmGetViewport(this.__mb) },
  #|    addWidget(pos, node, scroll, vert, horiz) {
  #|      B.cmAddWidget(this.__mb, pos, node, !!scroll, vert || "", horiz || "")
  #|    },
  #|    triggerOnKeyDown(e) { B.cmTrigger(this.__mb, "keydown", fakeEvent(e)) },
  #|    triggerOnKeyPress(e) { B.cmTrigger(this.__mb, "keypress", fakeEvent(e)) },
  #|    triggerOnKeyUp(e) { B.cmTrigger(this.__mb, "keyup", fakeEvent(e)) },
  #|    triggerOnMouseDown(e) { B.cmTrigger(this.__mb, "mousedown", fakeEvent(e)) },
  #|    execCommand(cmd) {
  #|      if (commands.hasOwnProperty(cmd)) return commands[cmd].call(null, this)
  #|    },
  #|    triggerElectric(text) { B.cmTriggerElectric(this.__mb, text) },
  #|    findPosH(from, amount, unit, visually) { return B.cmFindPosH(this.__mb, from, amount, unit, !!visually) },
  #|    moveH(dir, unit) { B.cmMoveH(this.__mb, dir, unit) },
  #|    deleteH(dir, unit) { B.cmDeleteH(this.__mb, dir, unit) },
  #|    findPosV(from, amount, unit, goalColumn) {
  #|      return B.cmFindPosV(this.__mb, from, amount, unit, goalColumn == null ? null : goalColumn)
  #|    },
  #|    moveV(dir, unit) { B.cmMoveV(this.__mb, dir, unit) },
  #|    findWordAt(pos) { return B.cmFindWordAt(this.__mb, pos) },
  #|    toggleOverwrite(value) { B.cmToggleOverwrite(this.__mb, value == null ? null : !!value) },
  #|    hasFocus() { return B.cmHasFocus(this.__mb) },
  #|    isReadOnly() { return B.cmIsReadOnly(this.__mb) },
  #|    scrollTo(x, y) { B.cmScrollTo(this.__mb, x == null ? null : x, y == null ? null : y) },
  #|    getScrollInfo() { return B.cmGetScrollInfo(this.__mb) },
  #|    scrollIntoView(range, margin) {
  #|      if (range == null) {
  #|        B.cmScrollIntoView(this.__mb, null, null, margin == null ? null : margin)
  #|        return
  #|      } else if (typeof range == "number") {
  #|        range = {from: Pos(range, 0), to: null}
  #|      } else if (range.from == null) {
  #|        range = {from: range, to: null}
  #|      }
  #|      if (!range.to) range.to = range.from
  #|      if (range.from.line != null)
  #|        B.cmScrollIntoView(this.__mb, range.from, range.to, margin || 0)
  #|      else
  #|        B.cmScrollCoordsIntoView(this.__mb, range.from, range.to, margin || 0)
  #|    },
  #|    setSize(width, height) {
  #|      let interpret = val => typeof val == "number" || /^\d+$/.test(String(val)) ? val + "px" : val
  #|      B.cmSetSize(this.__mb, width == null ? null : interpret(width), height == null ? null : interpret(height))
  #|    },
  #|    operation(f) {
  #|      if (B.cmCurOp(this.__mb)) return f()
  #|      B.cmStartOperation(this.__mb)
  #|      try { return f() } finally { B.cmEndOperation(this.__mb) }
  #|    },
  #|    startOperation() { B.cmStartOperation(this.__mb) },
  #|    endOperation() { B.cmEndOperation(this.__mb) },
  #|    refresh() { B.cmRefresh(this.__mb) },
  #|    swapDoc(doc) {
  #|      let old = J.wrapDoc(B.cmSwapDoc(this.__mb, doc.__mb))
  #|      this.options.mode = doc.modeOption
  #|      return old
  #|    },
  #|    phrase(text) {
  #|      let phrases = this.options.phrases
  #|      return phrases && Object.prototype.hasOwnProperty.call(phrases, text) ? phrases[text] : text
  #|    },
  #|    getInputField() { return B.cmGetInputField(this.__mb) },
  #|    getWrapperElement() { return B.cmGetWrapper(this.__mb) },
  #|    getScrollerElement() { return B.cmGetScroller(this.__mb) },
  #|    getGutterElement() { return B.cmGetGutters(this.__mb) }
  #|  }
  #|  Object.defineProperties(CodeMirror.prototype, Object.getOwnPropertyDescriptors(cmProto))
  #|  mbEvents(CodeMirror.prototype, "editor")
  #|  // Doc methods are also available on editors.
  #|  for (const name in docMethods) if (!CodeMirror.prototype.hasOwnProperty(name))
  #|    CodeMirror.prototype[name] = function(...args) { let d = this.doc; return d[name].apply(d, args) }
  #|  const origDocExt = CodeMirror.defineDocExtension
  #|  CodeMirror.defineDocExtension = (name, func) => {
  #|    origDocExt(name, func)
  #|    if (!CodeMirror.prototype.hasOwnProperty(name))
  #|      CodeMirror.prototype[name] = function(...args) { let d = this.doc; return d[name].apply(d, args) }
  #|  }
  #|
  #|  function fakeEvent(e) {
  #|    if (!e.preventDefault) e.preventDefault = function() { this.defaultPrevented = true }
  #|    if (!e.stopPropagation) e.stopPropagation = function() {}
  #|    return e
  #|  }
  #|
  #|  // ---- Modes -------------------------------------------------------------------
  #|  const modes = {}, mimeModes = {}, modeExtensions = {}
  #|  CodeMirror.modes = modes
  #|  CodeMirror.mimeModes = mimeModes
  #|  // MIME types registered by the MoonBit modes.
  #|  Object.assign(mimeModes, B.mimeSpecs())
  #|  CodeMirror.modeExtensions = modeExtensions
  #|  CodeMirror.defineMode = function(name, mode) {
  #|    // Legacy behavior: the first defined mode becomes the default mode.
  #|    if (!CodeMirror.defaults.mode && name != "null") CodeMirror.defaults.mode = name
  #|    if (arguments.length > 2) mode.dependencies = Array.prototype.slice.call(arguments, 2)
  #|    modes[name] = mode
  #|    B.defineJsMode(name)
  #|  }
  #|  CodeMirror.defineMIME = (mime, spec) => {
  #|    mimeModes[mime] = spec
  #|    B.defineMime(mime, typeof spec == "string" ? {name: spec} : specToJson(spec))
  #|  }
  #|  // Whether a value survives a JSON round trip unchanged.
  #|  function isPlainJson(v, depth) {
  #|    if (v == null || typeof v == "string" || typeof v == "boolean") return true
  #|    if (typeof v == "number") return isFinite(v)
  #|    if (depth > 8 || typeof v != "object") return false
  #|    if (Array.isArray(v)) return v.every(x => isPlainJson(x, depth + 1))
  #|    let proto = Object.getPrototypeOf(v)
  #|    if (proto != Object.prototype && proto != null) return false
  #|    for (const k in v) if (!isPlainJson(v[k], depth + 1)) return false
  #|    return true
  #|  }
  #|  // RegExps (as {source, flags}) in the options that take them as data.
  #|  function regexpsToJson(v, depth) {
  #|    if (v instanceof RegExp) return {source: v.source, flags: v.flags}
  #|    if (depth > 8 || v == null || typeof v != "object") return v
  #|    if (Array.isArray(v)) return v.map(x => regexpsToJson(x, depth + 1))
  #|    let proto = Object.getPrototypeOf(v)
  #|    if (proto != Object.prototype && proto != null) return v
  #|    let o = {}
  #|    for (const k in v) o[k] = regexpsToJson(v[k], depth + 1)
  #|    return o
  #|  }
  #|  function specToJson(spec) {
  #|    let o = {}
  #|    for (const k in spec) {
  #|      let v = spec[k]
  #|      if (k == "tags" || k == "scriptTypes") v = regexpsToJson(v, 0)
  #|      if (isPlainJson(v, 0)) o[k] = v
  #|      else o[k] = {$jsref: J.ref(v)}
  #|    }
  #|    return o
  #|  }
  #|  // Non-JSON spec values are kept here and referenced by id.
  #|  const refs = []
  #|  J.ref = v => { refs.push(v); return refs.length - 1 }
  #|  J.deref = i => refs[i]
  #|  J.specFromJson = o => {
  #|    if (o == null) return null
  #|    let spec = {}
  #|    for (const k in o) {
  #|      let v = o[k]
  #|      spec[k] = v && typeof v == "object" && "$jsref" in v ? refs[v.$jsref] : v
  #|    }
  #|    return spec
  #|  }
  #|  J.specToJson = specToJson
  #|  CodeMirror.resolveMode = function(spec) {
  #|    if (typeof spec == "string" && mimeModes.hasOwnProperty(spec)) {
  #|      spec = mimeModes[spec]
  #|    } else if (spec && typeof spec.name == "string" && mimeModes.hasOwnProperty(spec.name)) {
  #|      let found = mimeModes[spec.name]
  #|      if (typeof found == "string") found = {name: found}
  #|      spec = Object.assign(Object.create(found), spec)
  #|      spec.name = found.name
  #|    } else if (typeof spec == "string" && /^[\w\-]+\/[\w\-]+\+xml$/.test(spec)) {
  #|      return CodeMirror.resolveMode("application/xml")
  #|    } else if (typeof spec == "string" && /^[\w\-]+\/[\w\-]+\+json$/.test(spec)) {
  #|      return CodeMirror.resolveMode("application/json")
  #|    }
  #|    if (typeof spec == "string") return {name: spec}
  #|    else return spec || {name: "null"}
  #|  }
  #|  CodeMirror.getMode = function(options, spec) {
  #|    spec = CodeMirror.resolveMode(spec)
  #|    let mfactory = modes[spec.name]
  #|    if (!mfactory) return B.getMbMode(options, specToJson(spec))
  #|    let modeObj = mfactory(options, spec)
  #|    if (modeExtensions.hasOwnProperty(spec.name)) {
  #|      let exts = modeExtensions[spec.name]
  #|      for (let prop in exts) {
  #|        if (!exts.hasOwnProperty(prop)) continue
  #|        if (modeObj.hasOwnProperty(prop)) modeObj["_" + prop] = modeObj[prop]
  #|        modeObj[prop] = exts[prop]
  #|      }
  #|    }
  #|    modeObj.name = spec.name
  #|    if (spec.helperType) modeObj.helperType = spec.helperType
  #|    if (spec.modeProps) for (let prop in spec.modeProps) modeObj[prop] = spec.modeProps[prop]
  #|    return modeObj
  #|  }
  #|  CodeMirror.extendMode = function(mode, properties) {
  #|    let exts = modeExtensions.hasOwnProperty(mode) ? modeExtensions[mode] : (modeExtensions[mode] = {})
  #|    Object.assign(exts, properties)
  #|    B.extendMode(mode, specToJson(properties))
  #|  }
  #|  CodeMirror.copyState = function(mode, state) {
  #|    if (state === true) return state
  #|    if (mode.copyState) return mode.copyState(state)
  #|    let nstate = {}
  #|    for (let n in state) {
  #|      let val = state[n]
  #|      if (val instanceof Array) val = val.concat([])
  #|      nstate[n] = val
  #|    }
  #|    return nstate
  #|  }
  #|  CodeMirror.innerMode = function(mode, state) {
  #|    let info
  #|    while (mode.innerMode) {
  #|      info = mode.innerMode(state)
  #|      if (!info || info.mode == mode) break
  #|      state = info.state
  #|      mode = info.mode
  #|    }
  #|    return info || {mode: mode, state: state}
  #|  }
  #|  CodeMirror.startState = (mode, a1, a2) => mode.startState ? mode.startState(a1, a2) : true
  #|  J.getJsModeFactory = name => modes[name]
  #|  J.callFactory = (name, options, spec) => {
  #|    return CodeMirror.getMode(options, J.specFromJson(spec))
  #|  }
  #|  J.modeOptions = mb => {
  #|    let cm = mb && mb.__js
  #|    return cm ? cm.options : defaults
  #|  }
  #|
  #|  // ---- String streams -----------------------------------------------------------------
  #|  function countColumn(string, end, tabSize, startIndex, startValue) {
  #|    if (end == null) {
  #|      end = string.search(/[^\s ]/)
  #|      if (end == -1) end = string.length
  #|    }
  #|    for (let i = startIndex || 0, n = startValue || 0;;) {
  #|      let nextTab = string.indexOf("\t", i)
  #|      if (nextTab < 0 || nextTab >= end) return n + (end - i)
  #|      n += nextTab - i
  #|      n += tabSize - (n % tabSize)
  #|      i = nextTab + 1
  #|    }
  #|  }
  #|  class StringStream {
  #|    constructor(string, tabSize, lineOracle) {
  #|      this.pos = this.start = 0
  #|      this.string = string
  #|      this.tabSize = tabSize || 8
  #|      this.lastColumnPos = this.lastColumnValue = 0
  #|      this.lineStart = 0
  #|      this.lineOracle = lineOracle
  #|    }
  #|    eol() {return this.pos >= this.string.length}
  #|    sol() {return this.pos == this.lineStart}
  #|    peek() {return this.string.charAt(this.pos) || undefined}
  #|    next() { if (this.pos < this.string.length) return this.string.charAt(this.pos++) }
  #|    eat(match) {
  #|      let ch = this.string.charAt(this.pos), ok
  #|      if (typeof match == "string") ok = ch == match
  #|      else ok = ch && (match.test ? match.test(ch) : match(ch))
  #|      if (ok) {++this.pos; return ch}
  #|    }
  #|    eatWhile(match) { let start = this.pos; while (this.eat(match)){} return this.pos > start }
  #|    eatSpace() {
  #|      let start = this.pos
  #|      while (/[\s ]/.test(this.string.charAt(this.pos))) ++this.pos
  #|      return this.pos > start
  #|    }
  #|    skipToEnd() {this.pos = this.string.length}
  #|    skipTo(ch) { let found = this.string.indexOf(ch, this.pos); if (found > -1) {this.pos = found; return true} }
  #|    backUp(n) {this.pos -= n}
  #|    column() {
  #|      if (this.lastColumnPos < this.start) {
  #|        this.lastColumnValue = countColumn(this.string, this.start, this.tabSize, this.lastColumnPos, this.lastColumnValue)
  #|        this.lastColumnPos = this.start
  #|      }
  #|      return this.lastColumnValue - (this.lineStart ? countColumn(this.string, this.lineStart, this.tabSize) : 0)
  #|    }
  #|    indentation() {
  #|      return countColumn(this.string, null, this.tabSize) -
  #|        (this.lineStart ? countColumn(this.string, this.lineStart, this.tabSize) : 0)
  #|    }
  #|    match(pattern, consume, caseInsensitive) {
  #|      if (typeof pattern == "string") {
  #|        let cased = str => caseInsensitive ? str.toLowerCase() : str
  #|        let substr = this.string.substr(this.pos, pattern.length)
  #|        if (cased(substr) == cased(pattern)) {
  #|          if (consume !== false) this.pos += pattern.length
  #|          return true
  #|        }
  #|      } else {
  #|        let match = this.string.slice(this.pos).match(pattern)
  #|        if (match && match.index > 0) return null
  #|        if (match && consume !== false) this.pos += match[0].length
  #|        return match
  #|      }
  #|    }
  #|    current() {return this.string.slice(this.start, this.pos)}
  #|    hideFirstChars(n, inner) {
  #|      this.lineStart += n
  #|      try { return inner() } finally { this.lineStart -= n }
  #|    }
  #|    lookAhead(n) { let oracle = this.lineOracle; return oracle && oracle.lookAhead(n) }
  #|    baseToken() { let oracle = this.lineOracle; return oracle && oracle.baseToken(this.pos) }
  #|  }
  #|  CodeMirror.StringStream = StringStream
  #|  CodeMirror.countColumn = countColumn
  #|  J.StringStream = (string, tabSize, oracle) => new StringStream(string, tabSize, oracle)
  #|
  #|  // ---- Commands and keymaps --------------------------------------------------------
  #|  const commands = {}
  #|  CodeMirror.commands = commands
  #|  for (const name of B.commandNames()) {
  #|    const f = cm => B.runCommand(cm.__mb, name)
  #|    f.__mbCommand = name
  #|    commands[name] = f
  #|  }
  #|  J.lookupJsCommand = name => {
  #|    let f = commands[name]
  #|    if (!f || f.__mbCommand == name) return null
  #|    return f
  #|  }
  #|  J.callCommand = (f, mb) => f(mb.__js) === Pass
  #|  const keyMap = {}
  #|  CodeMirror.keyMap = keyMap
  #|  for (const name of B.keyMapNames()) keyMap[name] = B.exportKeyMap(name)
  #|  J.keyMap = name => keyMap[name]
  #|  J.keyMapBinding = (map, key) => map.call ? map.call(key, null) : map[key]
  #|  J.keyMapFallthrough = map => {
  #|    let f = map.fallthrough
  #|    return f == null ? [] : Array.isArray(f) ? f : [f]
  #|  }
  #|  J.callBinding = (f, mb, pos) => f(mb.__js, pos == null ? undefined : pos) === Pass
  #|  function normalizeKeyName(name) {
  #|    let parts = name.split(/-(?!$)/)
  #|    name = parts[parts.length - 1]
  #|    let alt, ctrl, shift, cmd
  #|    for (let i = 0; i < parts.length - 1; i++) {
  #|      let mod = parts[i]
  #|      if (/^(cmd|meta|m)$/i.test(mod)) cmd = true
  #|      else if (/^a(lt)?$/i.test(mod)) alt = true
  #|      else if (/^(c|ctrl|control)$/i.test(mod)) ctrl = true
  #|      else if (/^s(hift)?$/i.test(mod)) shift = true
  #|      else throw new Error("Unrecognized modifier name: " + mod)
  #|    }
  #|    if (alt) name = "Alt-" + name
  #|    if (ctrl) name = "Ctrl-" + name
  #|    if (cmd) name = "Cmd-" + name
  #|    if (shift) name = "Shift-" + name
  #|    return name
  #|  }
  #|  CodeMirror.normalizeKeyMap = function(keymap) {
  #|    let copy = {}
  #|    for (let keyname in keymap) if (keymap.hasOwnProperty(keyname)) {
  #|      let value = keymap[keyname]
  #|      if (/^(name|fallthrough|(de|at)tach)$/.test(keyname)) continue
  #|      if (value == "...") { delete keymap[keyname]; continue }
  #|      let keys = keyname.split(" ").map(normalizeKeyName)
  #|      for (let i = 0; i < keys.length; i++) {
  #|        let val, name
  #|        if (i == keys.length - 1) { name = keys.join(" "); val = value }
  #|        else { name = keys.slice(0, i + 1).join(" "); val = "..." }
  #|        let prev = copy[name]
  #|        if (!prev) copy[name] = val
  #|        else if (prev != val) throw new Error("Inconsistent bindings for " + name)
  #|      }
  #|      delete keymap[keyname]
  #|    }
  #|    for (let prop in copy) keymap[prop] = copy[prop]
  #|    return keymap
  #|  }
  #|  CodeMirror.lookupKey = function lookupKey(key, map, handle, context) {
  #|    map = typeof map == "string" ? keyMap[map] : map
  #|    let found = map.call ? map.call(key, context) : map[key]
  #|    if (found === false) return "nothing"
  #|    if (found === "...") return "multi"
  #|    if (found != null && handle(found)) return "handled"
  #|    if (map.fallthrough) {
  #|      if (!Array.isArray(map.fallthrough)) return lookupKey(key, map.fallthrough, handle, context)
  #|      for (let i = 0; i < map.fallthrough.length; i++) {
  #|        let result = lookupKey(key, map.fallthrough[i], handle, context)
  #|        if (result) return result
  #|      }
  #|    }
  #|  }
  #|  CodeMirror.isModifierKey = value => {
  #|    let name = typeof value == "string" ? value : B.keyNameOfCode(value.keyCode)
  #|    return name == "Ctrl" || name == "Alt" || name == "Shift" || name == "Mod"
  #|  }
  #|  CodeMirror.keyName = (event, noShift) => B.keyName(event, !!noShift)
  #|  CodeMirror.keyNames = B.keyNames()
  #|
  #|  // ---- Helpers -----------------------------------------------------------------------
  #|  const helpers = {}
  #|  CodeMirror.helpers = helpers
  #|  CodeMirror.registerHelper = function(type, name, value) {
  #|    if (!helpers.hasOwnProperty(type)) helpers[type] = CodeMirror[type] = {_global: []}
  #|    helpers[type][name] = value
  #|    B.registerHelper(type, name, value)
  #|  }
  #|  CodeMirror.registerGlobalHelper = function(type, name, predicate, value) {
  #|    CodeMirror.registerHelper(type, name, value)
  #|    helpers[type]._global.push({pred: predicate, val: value})
  #|    B.registerGlobalHelper(type, name, predicate, value)
  #|  }
  #|
  #|  // ---- Misc utilities exposed by CodeMirror -----------------------------------------
  #|  CodeMirror.splitLines = str => str.split(/\r\n?|\n/)
  #|  CodeMirror.isWordChar = ch => B.isWordChar(ch)
  #|  CodeMirror.changeEnd = change => {
  #|    if (!change.text) return change.to
  #|    return Pos(change.from.line + change.text.length - 1,
  #|               change.text[change.text.length - 1].length + (change.text.length == 1 ? change.from.ch : 0))
  #|  }
  #|  CodeMirror.findColumn = (string, goal, tabSize) => B.findColumn(string, goal, tabSize)
  #|  CodeMirror.contains = (parent, child) => {
  #|    if (child.nodeType == 3) child = child.parentNode
  #|    return parent.contains(child)
  #|  }
  #|  CodeMirror.addClass = (node, cls) => B.addClass(node, cls)
  #|  CodeMirror.rmClass = (node, cls) => B.rmClass(node, cls)
  #|  CodeMirror.elt = function elt(tag, content, className, style) {
  #|    let e = document.createElement(tag)
  #|    if (className) e.className = className
  #|    if (style) e.style.cssText = style
  #|    if (typeof content == "string") e.appendChild(document.createTextNode(content))
  #|    else if (content) for (let i = 0; i < content.length; ++i) e.appendChild(content[i])
  #|    return e
  #|  }
  #|  CodeMirror.inputStyles = {textarea: true, contenteditable: true}
  #|  CodeMirror.fromTextArea = function(textarea, options) {
  #|    options = options ? Object.assign({}, options) : {}
  #|    options.value = textarea.value
  #|    if (!options.tabindex && textarea.tabIndex) options.tabindex = textarea.tabIndex
  #|    if (!options.placeholder && textarea.placeholder) options.placeholder = textarea.placeholder
  #|    if (options.autofocus == null) {
  #|      let hasFocus = document.activeElement
  #|      options.autofocus = hasFocus == textarea ||
  #|        textarea.getAttribute("autofocus") != null && hasFocus == document.body
  #|    }
  #|    function save() { textarea.value = cm.getValue() }
  #|    let realSubmit
  #|    if (textarea.form) {
  #|      on(textarea.form, "submit", save)
  #|      if (!options.leaveSubmitMethodAlone) {
  #|        let form = textarea.form
  #|        realSubmit = form.submit
  #|        try {
  #|          let wrappedSubmit = form.submit = () => {
  #|            save()
  #|            form.submit = realSubmit
  #|            form.submit()
  #|            form.submit = wrappedSubmit
  #|          }
  #|        } catch(e) {}
  #|      }
  #|    }
  #|    options.finishInit = cm => {
  #|      cm.save = save
  #|      cm.getTextArea = () => textarea
  #|      cm.toTextArea = () => {
  #|        cm.toTextArea = isNaN
  #|        save()
  #|        textarea.parentNode.removeChild(cm.getWrapperElement())
  #|        textarea.style.display = ""
  #|        if (textarea.form) {
  #|          off(textarea.form, "submit", save)
  #|          if (!options.leaveSubmitMethodAlone && typeof textarea.form.submit == "function")
  #|            textarea.form.submit = realSubmit
  #|        }
  #|      }
  #|    }
  #|    textarea.style.display = "none"
  #|    let cm = CodeMirror(node => textarea.parentNode.insertBefore(node, textarea.nextSibling), options)
  #|    return cm
  #|  }
  #|  // finishInit support
  #|  initHooks.unshift(cm => { if (cm.options.finishInit) cm.options.finishInit(cm) })
  #|
  #|  J.CodeMirror = CodeMirror
  #|  J.isFunction = f => typeof f == "function"
  #|  J.call = (f, ...args) => f(...args)
  #|  J.toArray = a => Array.from(a)
  #|  return J
  #|}
