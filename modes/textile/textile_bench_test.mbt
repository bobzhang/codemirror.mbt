///|
test "Textile phrase and image lookahead scaling" (b : @bench.T) {
  for count in [1000, 2000] {
    let mentions = "Contacts: " + "@alice ".repeat(count)
    b.bench(name="contacts " + count.to_string(), () => {
      b.keep(@textile.State::new().tokenize_line(mentions))
    })
    let repeated = "!x(a! ".repeat(count)
    b.bench(name="repeated images " + count.to_string(), () => {
      b.keep(@textile.State::new().tokenize_line(repeated))
    })
    let image = "!https://example.org/media/" +
      "a(".repeat(count) +
      "photo" +
      ")".repeat(count) +
      ".png!"
    b.bench(name="image " + count.to_string(), () => {
      b.keep(@textile.State::new().tokenize_line(image))
    })
  }
}
