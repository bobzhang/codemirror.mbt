// Linters wrapping JavaScript libraries (ports of
// addon/lint/javascript-lint.js, addon/lint/css-lint.js,
// addon/lint/html-lint.js, addon/lint/json-lint.js,
// addon/lint/yaml-lint.js and addon/lint/coffeescript-lint.js). The
// libraries (JSHint, CSSLint, HTMLHint, jsonlint, js-yaml, coffeelint) are
// looked up on `window` when linting.

///|
extern "js" fn javascript_validator(
  text : String,
  options : JsVal,
  pos : JsVal,
) -> JsVal =
  #|(text, options, Pos) => {
  #|  if (!window.JSHINT) {
  #|    if (window.console) window.console.error("Error: window.JSHINT not defined, CodeMirror JavaScript linting cannot run.");
  #|    return [];
  #|  }
  #|  if (!options.indent) options.indent = 1;
  #|  JSHINT(text, options, options.globals);
  #|  var errors = JSHINT.data().errors, result = [];
  #|  if (errors) for (var i = 0; i < errors.length; i++) {
  #|    var error = errors[i];
  #|    if (error) {
  #|      if (error.line <= 0) {
  #|        if (window.console) window.console.warn("Cannot display JSHint error (invalid line " + error.line + ")", error);
  #|        continue;
  #|      }
  #|      var start = error.character - 1, end = start + 1;
  #|      if (error.evidence) {
  #|        var index = error.evidence.substring(start).search(/.\b/);
  #|        if (index > -1) end += index;
  #|      }
  #|      result.push({
  #|        message: error.reason,
  #|        severity: error.code ? (error.code.startsWith('W') ? "warning" : "error") : "error",
  #|        from: Pos(error.line - 1, start),
  #|        to: Pos(error.line - 1, end)
  #|      });
  #|    }
  #|  }
  #|  return result;
  #|}

///|
extern "js" fn css_validator(
  text : String,
  options : JsVal,
  pos : JsVal,
) -> JsVal =
  #|(text, options, Pos) => {
  #|  var found = [];
  #|  if (!window.CSSLint) {
  #|    if (window.console) window.console.error("Error: window.CSSLint not defined, CodeMirror CSS linting cannot run.");
  #|    return found;
  #|  }
  #|  var results = CSSLint.verify(text, options), messages = results.messages, message = null;
  #|  for (var i = 0; i < messages.length; i++) {
  #|    message = messages[i];
  #|    var startLine = message.line - 1, endLine = message.line - 1, startCol = message.col - 1, endCol = message.col;
  #|    found.push({from: Pos(startLine, startCol), to: Pos(endLine, endCol), message: message.message, severity: message.type});
  #|  }
  #|  return found;
  #|}

///|
extern "js" fn html_validator(
  text : String,
  options : JsVal,
  pos : JsVal,
) -> JsVal =
  #|(text, options, Pos) => {
  #|  var defaultRules = {"tagname-lowercase": true, "attr-lowercase": true, "attr-value-double-quotes": true,
  #|    "doctype-first": false, "tag-pair": true, "spec-char-escape": true, "id-unique": true,
  #|    "src-not-empty": true, "attr-no-duplication": true};
  #|  var found = [];
  #|  var HTMLHint = window.HTMLHint;
  #|  if (HTMLHint && !HTMLHint.verify) {
  #|    if (typeof HTMLHint.default !== 'undefined') HTMLHint = HTMLHint.default;
  #|    else HTMLHint = HTMLHint.HTMLHint;
  #|  }
  #|  if (!HTMLHint) {
  #|    if (window.console) window.console.error("Error: HTMLHint not found, not defined on window, or not available through define/require, CodeMirror HTML linting cannot run.");
  #|    return found;
  #|  }
  #|  var messages = HTMLHint.verify(text, options && options.rules || defaultRules);
  #|  for (var i = 0; i < messages.length; i++) {
  #|    var message = messages[i];
  #|    var startLine = message.line - 1, endLine = message.line - 1, startCol = message.col - 1, endCol = message.col;
  #|    found.push({from: Pos(startLine, startCol), to: Pos(endLine, endCol), message: message.message, severity: message.type});
  #|  }
  #|  return found;
  #|}

///|
extern "js" fn json_validator(text : String, pos : JsVal) -> JsVal =
  #|(text, Pos) => {
  #|  var found = [];
  #|  if (!window.jsonlint) {
  #|    if (window.console) window.console.error("Error: window.jsonlint not defined, CodeMirror JSON linting cannot run.");
  #|    return found;
  #|  }
  #|  var jsonlint = window.jsonlint.parser || window.jsonlint
  #|  jsonlint.parseError = function(str, hash) {
  #|    var loc = hash.loc;
  #|    found.push({from: Pos(loc.first_line - 1, loc.first_column), to: Pos(loc.last_line - 1, loc.last_column), message: str});
  #|  };
  #|  try { jsonlint.parse(text); } catch (e) {}
  #|  return found;
  #|}

///|
extern "js" fn yaml_validator(text : String, pos : JsVal) -> JsVal =
  #|(text, Pos) => {
  #|  var found = [];
  #|  if (!window.jsyaml) {
  #|    if (window.console) window.console.error("Error: window.jsyaml not defined, CodeMirror YAML linting cannot run.");
  #|    return found;
  #|  }
  #|  try { jsyaml.loadAll(text); }
  #|  catch (e) {
  #|    var loc = e.mark, from = loc ? Pos(loc.line, loc.column) : Pos(0, 0), to = from;
  #|    found.push({from: from, to: to, message: e.message});
  #|  }
  #|  return found;
  #|}

///|
extern "js" fn coffeescript_validator(text : String, pos : JsVal) -> JsVal =
  #|(text, Pos) => {
  #|  var found = [];
  #|  if (!window.coffeelint) {
  #|    if (window.console) window.console.error("Error: window.coffeelint not defined, CodeMirror CoffeeScript linting cannot run.");
  #|    return found;
  #|  }
  #|  try {
  #|    var res = coffeelint.lint(text);
  #|    for (var i = 0; i < res.length; i++) {
  #|      var err = res[i], loc = err.lineNumber;
  #|      found.push({from: Pos(loc - 1, 0), to: Pos(loc, 0), severity: err.level, message: err.message});
  #|    }
  #|  } catch (e) {
  #|    found.push({from: Pos(e.location.first_line, 0), to: Pos(e.location.last_line, e.location.last_column),
  #|                severity: 'error', message: e.message});
  #|  }
  #|  return found;
  #|}

///|
fn pos_fn() -> JsVal {
  @jsapi.js_codemirror().get("Pos")
}

///|
fn init {
  @jsapi.register_js_helper(
    "lint",
    "javascript",
    @jsapi.js_function(args => {
      javascript_validator(args.index(0).as_string(), args.index(1), pos_fn())
    }),
  )
  @jsapi.register_js_helper(
    "lint",
    "css",
    @jsapi.js_function(args => {
      css_validator(args.index(0).as_string(), args.index(1), pos_fn())
    }),
  )
  @jsapi.register_js_helper(
    "lint",
    "html",
    @jsapi.js_function(args => {
      html_validator(args.index(0).as_string(), args.index(1), pos_fn())
    }),
  )
  @jsapi.register_js_helper(
    "lint",
    "json",
    @jsapi.js_function(args => {
      json_validator(args.index(0).as_string(), pos_fn())
    }),
  )
  @jsapi.register_js_helper(
    "lint",
    "yaml",
    @jsapi.js_function(args => {
      yaml_validator(args.index(0).as_string(), pos_fn())
    }),
  )
  @jsapi.register_js_helper(
    "lint",
    "coffeescript",
    @jsapi.js_function(args => {
      coffeescript_validator(args.index(0).as_string(), pos_fn())
    }),
  )
}
