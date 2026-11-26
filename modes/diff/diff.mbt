// Diff mode (port of mode/diff/diff.js).

///|
fn token_name(ch : String) -> String? {
  match ch {
    "+" => Some("positive")
    "-" => Some("negative")
    "@" => Some("meta")
    _ => None
  }
}

///|
let trailing_ws_re : @js.RegExp = @js.RegExp::new("[\\t ]+?$")

///|
fn token(stream : @mode.StringStream) -> String? {
  let tw_pos = trailing_ws_re.search(stream.string)
  if !stream.sol() || tw_pos == 0 {
    stream.skip_to_end()
    return match token_name(@js.str_char_at(stream.string, 0)) {
      Some(n) => Some("error " + n)
      None => Some("error")
    }
  }
  let name = token_name(stream.peek().unwrap_or(""))
  if name is None {
    stream.skip_to_end()
  }
  if tw_pos == -1 {
    stream.skip_to_end()
  } else {
    stream.pos = tw_pos
  }
  name
}

///|
pub fn register() -> Unit {
  @mode.define_mode("diff", (_, _) => @mode.Mode::stateless("diff", token))
  @mode.define_mime("text/x-diff", @mode.ModeSpec::new("diff"))
}

///|
fn init {
  register()
}
