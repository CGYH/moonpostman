///|
// Equivalent to iconv-lite's lower-case, punctuation and year canonicalization.
fn iconv_dbcs_key(label : String) -> String {
  let value = label.trim().to_owned().to_lower()
  let mut end = value.length()
  if end >= 2 && value.has_prefix("\"") && value.has_suffix("\"") {
    end -= 1
  }
  if end >= 5 && value.get(end - 5).unwrap() == ':' {
    let mut year = true
    for i in (end - 4)..<end {
      let c = value.get(i).unwrap()
      if c < '0' || c > '9' {
        year = false
      }
    }
    if year {
      end -= 5
    }
  }
  let out = StringBuilder(capacity=end)
  for i in 0..<end {
    let c = value.get(i).unwrap()
    if (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') {
      out.write_char(Int32::unsafe_to_char(c.to_int()))
    }
  }
  out.to_string()
}

///|
// Reference DBCSDecoder.write/end: consume a valid sequence as one unit.
// On invalid or truncated input, replace only its first byte and replay
// the remaining bytes from the root, including any valid ASCII suffix.
fn iconv_dbcs_text(bytes : Array[Int32], codec : Int32) -> String {
  let out = StringBuilder(capacity=bytes.length())
  let mut start = 0
  while start < bytes.length() {
    let mut node = 0
    let mut cursor = start
    let mut finished = false
    while cursor < bytes.length() {
      let value = @internal_encoding.iconv_dbcs_value(
        codec,
        node,
        bytes[cursor] & 0xFF,
      )
      if value <= -1000 {
        node = -1000 - value
        cursor += 1
        continue
      }
      if value == -1 {
        break
      }
      let scalar = if value == -2 {
        let pointer = ((bytes[start] & 0xFF) - 0x81) * 12600 +
          ((bytes[start + 1] & 0xFF) - 0x30) * 1260 +
          ((bytes[start + 2] & 0xFF) - 0x81) * 10 +
          ((bytes[start + 3] & 0xFF) - 0x30)
        @internal_encoding.iconv_gb18030_scalar(pointer)
      } else if value <= -10 {
        let sequence = @internal_encoding.iconv_dbcs_sequence(
          codec,
          -10 - value,
        )
        for i in 0..<(sequence.length() - 1) {
          write_js_code_unit(out, sequence[i] & 0xFFFF)
        }
        sequence[sequence.length() - 1]
      } else {
        value
      }
      if scalar >= 0x10000 {
        let offset = scalar - 0x10000
        // Match the reference's UTF-16 bit operations even for pointers
        // above the Unicode range; its decoder does not reject those.
        write_js_code_unit(out, (0xD800 | (offset >> 10)) & 0xFFFF)
        write_js_code_unit(out, 0xDC00 | (offset & 0x3FF))
      } else {
        write_js_code_unit(out, scalar)
      }
      start = cursor + 1
      finished = true
      break
    }
    if !finished {
      out.write_char('\u{FFFD}')
      start += 1
    }
  }
  out.to_string()
}
