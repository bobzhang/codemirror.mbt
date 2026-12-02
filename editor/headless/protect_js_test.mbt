// On JavaScript, a listener that throws does not leave an operation open.

///|
extern "js" fn throw_js() -> Unit =
  #|() => { throw new Error("listener failed") }

///|
extern "js" fn catch_js(f : () -> Unit) -> Bool =
  #|(f) => { try { f(); return false } catch (e) { return true } }

///|
test "a throwing change listener leaves later events working" {
  let ed = @headless.Editor::new("a")
  let seen = []
  let failing = ed.doc().on("change", _ => throw_js())
  let threw = catch_js(() => ed.insert_text("x"))
  ed.doc().off("change", failing)
  ignore(ed.doc().on("change", _ => seen.push(ed.doc().get_value())))
  ed.insert_text("y")
  debug_inspect(
    (threw, seen),
    content=(
      #|(true, ["xya"])
    ),
  )
}
