///|
/// Deterministic source of UUID-shaped identifiers. Generated IDs keep the
/// version-4 layout and are unique per source; they are not random and never
/// depend on the clock, so acceptance output stays reproducible.
pub struct IdSource {
  mut counter : Int32
}

///|
pub fn IdSource::new() -> IdSource {
  { counter: 0, }
}

///|
/// Starts a deterministic source at `seed`. This is used when IDs must remain
/// unique within a process while tests can still inject a fixed starting point.
pub fn IdSource::from_seed(seed : Int32) -> IdSource {
  { counter: seed, }
}

///|
pub fn IdSource::next(self : IdSource) -> String {
  self.counter += 1
  "00000000-0000-4000-8000-" + hex_digits(self.counter, 12)
}

///|
fn hex_digits(value : Int32, width : Int32) -> String {
  let nibbles : Array[Int32] = []
  let mut remaining = value
  for _ in 0..<width {
    nibbles.push(remaining & 0xF)
    remaining = remaining >> 4
  }
  let builder = StringBuilder(capacity=width)
  let mut index = width - 1
  while index >= 0 {
    let nibble = nibbles[index]
    let code = if nibble < 10 { 48 + nibble } else { 87 + nibble }
    builder.write_char(Int32::unsafe_to_char(code))
    index -= 1
  }
  builder.to_string()
}
