///|
using @js {type RegExp}

///|
priv struct Editor {
  grammar : @shared.Grammar
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { grammar: self.grammar.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.grammar.read_token(
    stream.string[:],
    stream.pos,
    stream.line_start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("twig:inner", (_, _) => {
    @mode.Mode::new("twig:inner", _ => Editor::{
      grammar: @shared.Grammar::new(),
    })
  })
  @mode.define_mode("twig", (config, spec) => {
    let inner = @mode.get_mode(config, @mode.ModeSpec::new("twig:inner"))
    match spec.get("base") {
      Some(Null) | None => inner
      Some(base) =>
        @mode.multiplexing_mode(
          @mode.get_mode(config, @mode.ModeSpec::from_json(base)),
          [
            @mode.InnerMode::new(
              Re(RegExp::new("\\{[{#%]")),
              close=Re(RegExp::new("[}#%]\\}")),
              inner,
              parse_delimiters=true,
            ),
          ],
        )
    }
  })
  @mode.define_mime("text/x-twig", @mode.ModeSpec::new("twig"))
}

///|
fn init {
  register()
}
