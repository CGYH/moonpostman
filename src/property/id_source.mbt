///|
/// Deterministic source of UUID-shaped identifiers. Generated IDs keep the
/// version-4 layout and are unique per source; they are not random and never
/// depend on the clock, so acceptance output stays reproducible.
pub struct IdSource {
  mut counter : Int32
}

///|
/// Creates a deterministic source for tests and reproducible fixtures.
pub fn IdSource::new() -> IdSource {
  { counter: 0, }
}

///|
/// Creates a source that delegates every call to host entropy. When a backend
/// has no entropy source, `random_uuid` falls back to a time/process UID mix.
pub fn IdSource::random() -> IdSource {
  { counter: -1, }
}

///|
/// Starts a deterministic source at `seed`. This is used when IDs must remain
/// unique within a process while tests can still inject a fixed starting point.
pub fn IdSource::from_seed(seed : Int32) -> IdSource {
  { counter: if seed < 0 { 0 } else { seed }, }
}

///|
pub fn IdSource::next(self : IdSource) -> String {
  if self.counter < 0 {
    return random_uuid()
  }
  self.counter += 1
  "00000000-0000-4000-8000-" + hex_digits(self.counter, 12)
}

///|
/// Produces a version-4 UUID. The reference `uuid.v4` uses host randomness;
/// `moonbitlang/core/env` exposes it on js, wasm and native. The wasm-gc core
/// has no entropy callback, so the documented fallback uses the current clock
/// time mixed with the process-local owner counter.
pub fn random_uuid() -> String {
  match @env.rand(16) {
    Some(bytes) if bytes.length() >= 16 => uuid_from_bytes(bytes)
    _ =>
      "00000000-0000-4000-8000-" +
      hex_digits((@env.now().to_int() ^ next_uid()) & 0x7FFFFFFF, 12)
  }
}

///|
fn uuid_from_bytes(bytes : Bytes) -> String {
  let data : Array[Int32] = []
  for index in 0..<16 {
    data.push(bytes[index].to_int() & 0xFF)
  }
  data[6] = (data[6] & 0x0F) | 0x40
  data[8] = (data[8] & 0x3F) | 0x80
  let builder = StringBuilder(capacity=36)
  for index in 0..<16 {
    if index == 4 || index == 6 || index == 8 || index == 10 {
      builder.write_char('-')
    }
    builder.write_string(hex_digits(data[index], 2))
  }
  builder.to_string()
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
