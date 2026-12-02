// Cleanup that also runs when a JavaScript listener throws.

///|
extern "js" fn try_finally(body : () -> Unit, cleanup : () -> Unit) -> Unit =
  #|(body, cleanup) => { try { body() } finally { cleanup() } }
