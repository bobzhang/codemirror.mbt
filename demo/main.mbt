// A demo of the MoonBit port of CodeMirror 5, using the MoonBit API directly.

///|
let samples : Map[String, String] = {
  "javascript": "// Fibonacci, with a twist\nfunction fib(n) {\n  let [a, b] = [0, 1];\n  for (let i = 0; i < n; i++) [a, b] = [b, a + b];\n  return a;\n}\n\nconst nums = Array.from({length: 10}, (_, i) => fib(i));\nconsole.log(`fib: ${nums.join(\", \")}`, /\\d+/g.test(\"42\"));\n",
  "css": "/* A tiny stylesheet */\n@media screen and (max-width: 600px) {\n  body { margin: 0; }\n}\n\n.CodeMirror {\n  border: 1px solid #ccc;\n  font-family: monospace;\n  color: #333 !important;\n}\n",
  "htmlmixed": "<!doctype html>\n<html>\n  <head>\n    <style>\n      h1 { color: tomato; }\n    </style>\n  </head>\n  <body>\n    <h1 class=\"title\">Hello &amp; welcome</h1>\n    <script>\n      document.querySelector(\"h1\").onclick = () => alert(\"hi\");\n    </script>\n  </body>\n</html>\n",
  "xml": "<?xml version=\"1.0\"?>\n<!-- A note -->\n<note priority=\"high\">\n  <to>Tove</to>\n  <from>Jani</from>\n  <body><![CDATA[Don't forget me this weekend!]]></body>\n</note>\n",
}

///|
extern "js" fn url_param(name : String, default : String) -> String = "(n, d) => new URLSearchParams(location.search).get(n) || d"

///|
extern "js" fn load_theme_css(name : String) -> Unit =
  #|(name) => {
  #|  if (name == "default" || document.getElementById("theme-" + name)) return
  #|  const l = document.createElement("link")
  #|  l.rel = "stylesheet"; l.id = "theme-" + name; l.href = "../css/theme/" + name + ".css"
  #|  document.head.appendChild(l)
  #|}

///|
fn main {
  if !@js.has_dom() {
    return
  }
  let doc = @js.document()
  guard doc.get_element_by_id("editor") is Some(place) else { return }
  let mode = url_param("mode", "javascript")
  let theme = url_param("theme", "default")
  load_theme_css(theme)
  let cm = @core.Editor::create(
    place,
    config={
      "value": samples.get(mode).unwrap_or(""),
      "mode": mode,
      "theme": theme,
      "lineNumbers": true,
      "tabSize": 2,
      "inputStyle": url_param("input", "textarea"),
    },
  )
  // Mode and theme selectors.
  match doc.get_element_by_id("mode") {
    Some(sel) => {
      sel.set_value(mode)
      sel.add_event_listener("change", _ => {
        let m = sel.value()
        cm.set_option("mode", Json::string(m))
        cm.set_value(samples.get(m).unwrap_or(""))
      })
    }
    None => ()
  }
  match doc.get_element_by_id("theme") {
    Some(sel) => {
      sel.set_value(theme)
      sel.add_event_listener("change", _ => {
        let t = sel.value()
        load_theme_css(t)
        cm.set_option("theme", Json::string(t))
      })
    }
    None => ()
  }
  // Show cursor position and token type as the cursor moves.
  match doc.get_element_by_id("status") {
    Some(status) =>
      ignore(
        cm.on("cursorActivity", _ => {
          let pos = cm.get_cursor()
          let ty = cm.get_token_type_at(pos).unwrap_or("-")
          status.set_text_content(
            "Line \{pos.line() + 1}, column \{pos.ch() + 1} · token: \{ty} · mode: \{cm.get_mode_at(pos).name}",
          )
        }),
      )
    None => ()
  }
  @js.global_this().set("editor", @js.JsVal::wrap(cm))
}
