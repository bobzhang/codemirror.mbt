// A small editor for web pages, as an ES module: the editor core and the
// modes `rocq` and `jasmin`, without the CodeMirror 5 JavaScript API or the
// add-ons (see `bundle` for those). Positions are UTF-16 offsets in the text,
// like those of a `<textarea>`; line breaks count as one.

///|
/// Creates an editor at the end of `parent`, with line numbers. Tab indents by
/// two spaces, and `label` names the editor for screen readers.
pub fn create(
  parent : @js.Node,
  value : String,
  mode : String,
  label : String,
) -> @core.Editor {
  let editor = @core.Editor::create(parent, config={
    "value": value,
    "mode": mode,
    "lineNumbers": true,
    "indentUnit": 2,
    "tabSize": 2,
    "screenReaderLabel": label,
  })
  editor.set_extra_keys(
    Some(
      @commands.KeyMap::new({
        "Tab": Fn(cm => {
          cm.run_command(
            if cm.something_selected() {
              "indentMore"
            } else {
              "insertSoftTab"
            },
          )
        }),
        "Shift-Tab": Cmd("indentLess"),
      }),
    ),
  )
  editor
}

///|
pub fn get_value(editor : @core.Editor) -> String {
  editor.get_value()
}

///|
/// Shows another text: the cursor and the scroll position go to its start, and
/// undo does not go back past it.
pub fn set_value(editor : @core.Editor, value : String) -> Unit {
  editor.set_value(value)
  editor.get_doc().clear_history()
  editor.scroll_to(x=0, y=0)
}

///|
/// Calls `f` after each edit, with the offset of the first changed character.
/// The text before it is unchanged.
pub fn on_change(editor : @core.Editor, f : (Int32) -> Unit) -> Unit {
  ignore(
    editor.on("changes", args => {
      guard args is [_, Changes([first, .. rest]), ..] else { return }
      let mut from = first.from()
      for change in rest {
        if @selection.cmp(change.from(), from) < 0 {
          from = change.from()
        }
      }
      f(editor.index_from_pos(from))
    }),
  )
}

///|
/// Calls `f` when the cursor or the selection moves.
pub fn on_cursor(editor : @core.Editor, f : () -> Unit) -> Unit {
  ignore(editor.on("cursorActivity", _ => f()))
}

///|
/// The start of the selection.
pub fn cursor(editor : @core.Editor) -> Int32 {
  editor.index_from_pos(editor.get_cursor(which="from"))
}

///|
/// The line of an offset, from 0.
pub fn line_of(editor : @core.Editor, offset : Int32) -> Int32 {
  editor.pos_from_index(offset).line()
}

///|
/// The column of an offset in its line, from 0.
pub fn column_of(editor : @core.Editor, offset : Int32) -> Int32 {
  editor.pos_from_index(offset).ch()
}

///|
/// Selects a range, scrolls it into view and focuses the editor.
pub fn select(editor : @core.Editor, from : Int32, to : Int32) -> Unit {
  let start = editor.pos_from_index(from)
  editor.set_selection(start, head=editor.pos_from_index(to), scroll=false)
  reveal(editor, from)
  editor.focus()
}

///|
/// Scrolls an offset into view, with a few lines around it.
pub fn reveal(editor : @core.Editor, offset : Int32) -> Unit {
  editor.scroll_into_view(
    pos=editor.pos_from_index(offset),
    margin=3 * editor.default_text_height(),
  )
}

///|
/// Gives a range a CSS class, until `clear_mark`. The mark moves with edits
/// around it.
pub fn mark(
  editor : @core.Editor,
  from : Int32,
  to : Int32,
  class_name : String,
) -> @model.TextMarker {
  editor.mark_text(
    editor.pos_from_index(from),
    editor.pos_from_index(to),
    options=@model.MarkOptions::new(class_name~),
  )
}

///|
pub fn clear_mark(mark : @model.TextMarker) -> Unit {
  mark.clear()
}

///|
/// Gives a line, from 0, a CSS class, until `clear_line`. The class stays on
/// its line when lines are added or deleted above it. A line that does not
/// exist is ignored.
pub fn mark_line(
  editor : @core.Editor,
  line : Int32,
  class_name : String,
) -> @model.Line? {
  editor.add_line_class(Num(line), "wrap", class_name)
}

///|
/// Takes away the class that `mark_line` gave.
pub fn clear_line(
  editor : @core.Editor,
  line : @model.Line?,
  class_name : String,
) -> Unit {
  if line is Some(line) {
    ignore(editor.remove_line_class(Handle(line), "wrap", cls=class_name))
  }
}

///|
/// Runs `f` with the display updated once, at its end.
pub fn operation(editor : @core.Editor, f : () -> Unit) -> Unit {
  editor.operation(f)
}

///|
/// Measures the editor again, after its size or its font changed.
pub fn refresh(editor : @core.Editor) -> Unit {
  editor.refresh()
}

///|
pub fn focus(editor : @core.Editor) -> Unit {
  editor.focus()
}

///|
fn main {

}
