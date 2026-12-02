// The editor's theme class.

///|
let theme_class_re : @js.RegExp = @js.RegExp::new("\\s*cm-s-\\S+", flags="g")

///|
let theme_space_re : @js.RegExp = @js.RegExp::new("(^|\\s)\\s*", flags="g")

///|
fn theme_changed(cm : Editor) -> Unit {
  cm.display.wrapper.set_class_name(
    theme_class_re.replace(cm.display.wrapper.class_name(), "") +
    theme_space_re.replace(cm.options.theme, " cm-s-"),
  )
  clear_caches(cm)
}
