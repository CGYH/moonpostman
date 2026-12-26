///|
pub fn percent_encode_component(text : String) -> String {
  match percent_decode(text) {
    Some(decoded) => encode_uri_component(decoded)
    None => encode_uri_component(text)
  }
}

///|
/// Mirrors `encodeURIComponent`: unreserved characters plus the legacy
/// punctuation set are kept; all other code points are UTF-8 percent encoded.
pub fn encode_uri_component(text : String) -> String {
  let builder = StringBuilder(capacity=text.length())
  for ch in text {
    let code = ch.to_int()
    if (code >= 0x41 && code <= 0x5A) ||
      (code >= 0x61 && code <= 0x7A) ||
      (code >= 0x30 && code <= 0x39) ||
      code == 0x2D ||
      code == 0x2E ||
      code == 0x5F ||
      code == 0x7E ||
      code == 0x21 ||
      code == 0x2A ||
      code == 0x27 ||
      code == 0x28 ||
      code == 0x29 {
      builder.write_char(ch)
    } else {
      let bytes = utf8_char_bytes(code)
      for byte in bytes {
        builder.write_string("%" + encoding_hex(byte))
      }
    }
  }
  builder.to_string()
}

///|
fn encoding_hex(byte : Int32) -> String {
  let digits = "0123456789ABCDEF"
  digits[(byte >> 4) & 0xF:((byte >> 4) & 0xF) + 1].to_owned() +
  digits[byte & 0xF:(byte & 0xF) + 1].to_owned()
}

///|
fn utf8_char_bytes(code : Int32) -> Array[Int32] {
  if code <= 0x7F {
    [code]
  } else if code <= 0x7FF {
    [0xC0 | (code >> 6), 0x80 | (code & 0x3F)]
  } else if code <= 0xFFFF {
    [0xE0 | (code >> 12), 0x80 | ((code >> 6) & 0x3F), 0x80 | (code & 0x3F)]
  } else {
    [
      0xF0 | (code >> 18),
      0x80 | ((code >> 12) & 0x3F),
      0x80 | ((code >> 6) & 0x3F),
      0x80 | (code & 0x3F),
    ]
  }
}

///|
pub fn percent_decode(text : String) -> String? {
  let bytes : Array[Int32] = []
  let mut index = 0
  while index < text.length() {
    if text.get(index) == Some(0x25) {
      if index + 2 >= text.length() {
        return None
      }
      match (hex_value(text.get(index + 1)), hex_value(text.get(index + 2))) {
        (Some(high), Some(low)) => bytes.push(high * 16 + low)
        _ => return None
      }
      index += 3
    } else {
      match text.get(index) {
        Some(unit) => {
          let code = unit.to_int()
          if code < 0x80 {
            bytes.push(code)
          } else {
            return None
          }
        }
        None => return None
      }
      index += 1
    }
  }
  decode_utf8(bytes)
}

///|
fn hex_value(unit : UInt16?) -> Int32? {
  match unit {
    Some(value) =>
      if value >= 0x30 && value <= 0x39 {
        Some(value.to_int() - 0x30)
      } else if value >= 0x41 && value <= 0x46 {
        Some(value.to_int() - 0x41 + 10)
      } else if value >= 0x61 && value <= 0x66 {
        Some(value.to_int() - 0x61 + 10)
      } else {
        None
      }
    None => None
  }
}

///|
pub fn decode_utf8(bytes : Array[Int32]) -> String? {
  let builder = StringBuilder(capacity=bytes.length())
  let mut index = 0
  while index < bytes.length() {
    let first = bytes[index]
    if first < 0x80 {
      builder.write_char(Int32::unsafe_to_char(first))
      index += 1
    } else if first >= 0xC2 &&
      first <= 0xDF &&
      index + 1 < bytes.length() &&
      continuation(bytes[index + 1]) {
      builder.write_char(
        Int32::unsafe_to_char(((first & 0x1F) << 6) | (bytes[index + 1] & 0x3F)),
      )
      index += 2
    } else if first >= 0xE0 &&
      first <= 0xEF &&
      index + 2 < bytes.length() &&
      continuation(bytes[index + 1]) &&
      continuation(bytes[index + 2]) {
      let code = ((first & 0x0F) << 12) |
        ((bytes[index + 1] & 0x3F) << 6) |
        (bytes[index + 2] & 0x3F)
      if code < 0x800 || (code >= 0xD800 && code <= 0xDFFF) {
        return None
      }
      builder.write_char(Int32::unsafe_to_char(code))
      index += 3
    } else if first >= 0xF0 &&
      first <= 0xF4 &&
      index + 3 < bytes.length() &&
      continuation(bytes[index + 1]) &&
      continuation(bytes[index + 2]) &&
      continuation(bytes[index + 3]) {
      let code = ((first & 0x07) << 18) |
        ((bytes[index + 1] & 0x3F) << 12) |
        ((bytes[index + 2] & 0x3F) << 6) |
        (bytes[index + 3] & 0x3F)
      if code < 0x10000 || code > 0x10FFFF {
        return None
      }
      builder.write_char(Int32::unsafe_to_char(code))
      index += 4
    } else {
      return None
    }
  }
  Some(builder.to_string())
}

///|
fn continuation(byte : Int32) -> Bool {
  byte >= 0x80 && byte <= 0xBF
}

///|
/// String input follows Buffer.from(string).toString('base64') (UTF-8 bytes).
pub fn base64_encode_string(text : String) -> String {
  base64_encode(utf8_bytes_of(text))
}

///|
/// ArrayBuffer/Buffer inputs share the byte-array encoding path.
pub fn base64_encode_array_buffer(bytes : Array[Int32]) -> String {
  base64_encode(bytes)
}

///|
pub fn base64_encode(bytes : Array[Int32]) -> String {
  let alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
  let builder = StringBuilder(capacity=(bytes.length() + 2) / 3 * 4)
  let mut index = 0
  while index < bytes.length() {
    let a = bytes[index]
    let b = if index + 1 < bytes.length() { bytes[index + 1] } else { 0 }
    let c = if index + 2 < bytes.length() { bytes[index + 2] } else { 0 }
    let remaining = bytes.length() - index
    builder.write_string(
      alphabet[(a >> 2) & 0x3F:((a >> 2) & 0x3F) + 1].to_owned(),
    )
    builder.write_string(
      alphabet[((a & 0x03) << 4) | (b >> 4):(((a & 0x03) << 4) | (b >> 4)) + 1].to_owned(),
    )
    if remaining > 1 {
      builder.write_string(
        alphabet[((b & 0x0F) << 2) | (c >> 6):(((b & 0x0F) << 2) | (c >> 6)) + 1].to_owned(),
      )
    } else {
      builder.write_char('=')
    }
    if remaining > 2 {
      builder.write_string(alphabet[c & 0x3F:(c & 0x3F) + 1].to_owned())
    } else {
      builder.write_char('=')
    }
    index += 3
  }
  builder.to_string()
}

///|
pub fn base64_decode(text : String) -> Array[Int32]? {
  let values : Array[Int32] = []
  let mut index = 0
  while index < text.length() {
    let value = base64_value(text.get(index))
    if value == -2 {
      return None
    }
    values.push(value)
    index += 1
  }
  if values.length() % 4 != 0 {
    return None
  }
  let result : Array[Int32] = []
  let mut cursor = 0
  while cursor < values.length() {
    let a = values[cursor]
    let b = values[cursor + 1]
    let c = values[cursor + 2]
    let d = values[cursor + 3]
    result.push((a << 2) | (b >> 4))
    if c >= 0 {
      result.push(((b & 0x0F) << 4) | (c >> 2))
    }
    if d >= 0 {
      result.push(((c & 0x03) << 6) | d)
    }
    cursor += 4
  }
  Some(result)
}

///|
fn base64_value(unit : UInt16?) -> Int32 {
  match unit {
    Some(value) =>
      if value >= 0x41 && value <= 0x5A {
        value.to_int() - 0x41
      } else if value >= 0x61 && value <= 0x7A {
        value.to_int() - 0x61 + 26
      } else if value >= 0x30 && value <= 0x39 {
        value.to_int() - 0x30 + 52
      } else if value == 0x2B {
        62
      } else if value == 0x2F {
        63
      } else if value == 0x3D {
        -1
      } else {
        -2
      }
    None => -2
  }
}
