///|
fn utf7_text(bytes : Array[Int32], imap : Bool) -> String {
  let builder = StringBuilder(capacity=bytes.length())
  let direct : Array[Int32] = []
  let shift = if imap { 0x26 } else { 0x2B }
  let mut index = 0
  while index < bytes.length() {
    let byte = bytes[index] & 0xFF
    if byte == shift {
      builder.write_string(ascii_text(direct))
      direct.clear()
      index += 1
      if index < bytes.length() && bytes[index] == 0x2D {
        builder.write_char(Int32::unsafe_to_char(shift))
        index += 1
      } else {
        let encoded : Array[Int32] = []
        while index < bytes.length() &&
              utf7_base64_byte(bytes[index] & 0xFF, imap) {
          encoded.push(bytes[index] & 0xFF)
          index += 1
        }
        if index < bytes.length() && bytes[index] == 0x2D {
          index += 1
        }
        builder.write_string(decode_utf7_base64(encoded, imap))
      }
    } else {
      direct.push(byte)
      index += 1
    }
  }
  builder.write_string(ascii_text(direct))
  builder.to_string()
}

///|
fn utf7_base64_byte(byte : Int32, imap : Bool) -> Bool {
  (byte >= 0x41 && byte <= 0x5A) ||
  (byte >= 0x61 && byte <= 0x7A) ||
  (byte >= 0x30 && byte <= 0x39) ||
  byte == 0x2B ||
  byte == 0x2F ||
  (imap && byte == 0x2C)
}

///|
fn decode_utf7_base64(encoded : Array[Int32], imap : Bool) -> String {
  if encoded.length() == 0 {
    return ""
  }
  let builder = StringBuilder(capacity=encoded.length() + 3)
  for byte in encoded {
    builder.write_char(
      Int32::unsafe_to_char(if imap && byte == 0x2C { 0x2F } else { byte }),
    )
  }
  while builder.to_string().length() % 4 != 0 {
    builder.write_char('=')
  }
  match base64_decode(builder.to_string()) {
    Some(values) => {
      let data : Array[Byte] = values.map(fn(value) { value.to_byte() })
      match @internal_encoding.decode(Bytes::from_array(data), "UTF-16BE") {
        Ok(text) => text
        Err(_) => "\u{FFFD}"
      }
    }
    None => "\u{FFFD}"
  }
}

///|
fn sbcs_text(index : Int32, bytes : Array[Int32]) -> String {
  let table = @internal_encoding.iconv_sbcs_table(index).unwrap()
  let builder = StringBuilder(capacity=bytes.length())
  for byte in bytes {
    builder.write_char(Int32::unsafe_to_char(table[byte & 0xFF]))
  }
  builder.to_string()
}

///|
// The JS reference retains unpaired UTF-16 code units. Construct them through
// a substring of a valid surrogate pair rather than creating an invalid Char.
fn write_js_code_unit(builder : StringBuilder, unit : Int32) -> Unit {
  if unit >= 0xD800 && unit <= 0xDBFF {
    let scalar = 0x10000 + ((unit - 0xD800) << 10)
    let text = String::from_array([Int32::unsafe_to_char(scalar)])
    builder.write_string(text.unsafe_substring(start=0, end=1))
  } else if unit >= 0xDC00 && unit <= 0xDFFF {
    let scalar = 0x10000 + unit - 0xDC00
    let text = String::from_array([Int32::unsafe_to_char(scalar)])
    builder.write_string(text.unsafe_substring(start=1, end=2))
  } else {
    builder.write_char(Int32::unsafe_to_char(unit))
  }
}

///|
fn utf16_explicit_text(bytes : Array[Int32], big_endian : Bool) -> String {
  let out = StringBuilder(capacity=bytes.length() / 2)
  let mut index = 0
  while index + 1 < bytes.length() {
    let a = bytes[index] & 0xFF
    let b = bytes[index + 1] & 0xFF
    let unit = if big_endian { (a << 8) | b } else { (b << 8) | a }
    if index != 0 || unit != 0xFEFF {
      write_js_code_unit(out, unit)
    }
    index += 2
  }
  // iconv-lite/Node discard the incomplete last code unit.
  out.to_string()
}

///|
fn utf16_auto_text(bytes : Array[Int32]) -> String {
  if bytes.length() >= 2 {
    if bytes[0] == 0xFE && bytes[1] == 0xFF {
      return utf16_explicit_text(bytes, true)
    }
    if bytes[0] == 0xFF && bytes[1] == 0xFE {
      return utf16_explicit_text(bytes, false)
    }
  }
  let mut le = 0
  let mut be = 0
  let mut i = 0
  // Upstream counts possible ASCII code units in the first 100 characters.
  while i + 1 < bytes.length() && i < 200 {
    if bytes[i] == 0 && bytes[i + 1] != 0 {
      be += 1
    }
    if bytes[i] != 0 && bytes[i + 1] == 0 {
      le += 1
    }
    i += 2
  }
  utf16_explicit_text(bytes, be > le)
}

///|
fn utf32_auto_text(bytes : Array[Int32]) -> String {
  if bytes.length() >= 4 {
    if bytes[0] == 0xFF && bytes[1] == 0xFE && bytes[2] == 0 && bytes[3] == 0 {
      return utf32_explicit_text(bytes, false)
    }
    if bytes[0] == 0 && bytes[1] == 0 && bytes[2] == 0xFE && bytes[3] == 0xFF {
      return utf32_explicit_text(bytes, true)
    }
  }
  let mut le = 0
  let mut be = 0
  let mut i = 0
  // iconv-lite scores BMP units positively and invalid code points negatively.
  while i + 3 < bytes.length() && i < 400 {
    let a = bytes[i] & 0xFF
    let b = bytes[i + 1] & 0xFF
    let c = bytes[i + 2] & 0xFF
    let d = bytes[i + 3] & 0xFF
    if a != 0 || b > 0x10 {
      be -= 1
    }
    if d != 0 || c > 0x10 {
      le -= 1
    }
    if a == 0 && b == 0 && (c != 0 || d != 0) {
      be += 1
    }
    if (a != 0 || b != 0) && c == 0 && d == 0 {
      le += 1
    }
    i += 4
  }
  utf32_explicit_text(bytes, be > le)
}

///|
fn utf32_explicit_text(bytes : Array[Int32], big_endian : Bool) -> String {
  let mut start = 0
  if !big_endian &&
    bytes.length() >= 4 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xFE &&
    bytes[2] == 0 &&
    bytes[3] == 0 {
    start = 4
  } else if big_endian &&
    bytes.length() >= 4 &&
    bytes[0] == 0 &&
    bytes[1] == 0 &&
    bytes[2] == 0xFE &&
    bytes[3] == 0xFF {
    start = 4
  }
  let builder = StringBuilder(capacity=bytes.length() / 4)
  let mut index = start
  while index + 3 < bytes.length() {
    let b0 = bytes[index] & 0xFF
    let b1 = bytes[index + 1] & 0xFF
    let b2 = bytes[index + 2] & 0xFF
    let b3 = bytes[index + 3] & 0xFF
    let value = if big_endian {
      (b0 << 24) | (b1 << 16) | (b2 << 8) | b3
    } else {
      (b3 << 24) | (b2 << 16) | (b1 << 8) | b0
    }
    if value < 0 || value > 0x10FFFF {
      builder.write_char('\u{FFFD}')
    } else if value <= 0xFFFF {
      write_js_code_unit(builder, value)
    } else {
      builder.write_char(Int32::unsafe_to_char(value))
    }
    index += 4
  }
  // Like iconv-lite Utf32Decoder.end, drop any trailing incomplete unit.
  builder.to_string()
}

///|
// iconv-lite 0.6.3 InternalDecoderCesu8, retaining the legacy overlong NUL
// and raw UTF-16 units as well as its observable truncated-tail "0�" result.
fn cesu8_text(bytes : Array[Int32]) -> String {
  let out = StringBuilder(capacity=bytes.length())
  let mut acc = 0
  let mut pending = 0
  let mut sequence_bytes = 0
  for raw in bytes {
    let b = raw & 0xFF
    if (b & 0xC0) != 0x80 {
      if pending > 0 {
        out.write_char('\u{FFFD}')
        pending = 0
      }
      if b < 0x80 {
        write_js_code_unit(out, b)
      } else if b < 0xE0 {
        acc = b & 0x1F
        pending = 1
        sequence_bytes = 1
      } else if b < 0xF0 {
        acc = b & 0x0F
        pending = 2
        sequence_bytes = 1
      } else {
        out.write_char('\u{FFFD}')
      }
    } else if pending > 0 {
      acc = (acc << 6) | (b & 0x3F)
      pending -= 1
      sequence_bytes += 1
      if pending == 0 {
        if (sequence_bytes == 2 && acc < 0x80 && acc > 0) ||
          (sequence_bytes == 3 && acc < 0x800) {
          out.write_char('\u{FFFD}')
        } else {
          write_js_code_unit(out, acc)
        }
      }
    } else {
      out.write_char('\u{FFFD}')
    }
  }
  if pending > 0 {
    out.write_string("0\u{FFFD}")
  }
  let result = out.to_string()
  if result.get(0) == Some(0xFEFF) {
    result.unsafe_substring(start=1, end=result.length())
  } else {
    result
  }
}

///|
/// ArrayBuffer inputs follow the reference byte-to-code-unit path, not the
/// content charset decoder.
pub fn array_buffer_text(bytes : Array[Int32]) -> String {
  let builder = StringBuilder(capacity=bytes.length())
  for byte in bytes {
    builder.write_char(Int32::unsafe_to_char(byte & 0xFF))
  }
  builder.to_string()
}

///|
/// Decodes response stream bytes using the charset extracted from
/// Content-Type. Recognized WHATWG labels use the vendored encoding core;
/// unknown labels fall back to lossy UTF-8 like iconv-lite's default in the
/// fixed upstream. BOM stripping follows the declared UTF family only.
pub fn decode_response_bytes(bytes : Array[Int32], charset : String?) -> String {
  // Resolve DBCS aliases before WHATWG normalization merges different tables.
  if charset is Some(raw) {
    if @internal_encoding.iconv_dbcs_index(iconv_dbcs_key(raw)) is Some(codec) {
      return iconv_dbcs_text(bytes, codec)
    }
  }
  let mut label = match charset {
    Some(value) => normalize_charset_label(value)
    None => "UTF-8"
  }
  match label {
    "BASE64" => return base64_encode(bytes)
    "HEX" => return hex_text(bytes)
    "ISO-8859-1" => return latin1_text(bytes)
    "US-ASCII" => return ascii_text(bytes)
    _ => ()
  }
  match @internal_encoding.iconv_sbcs_index(label) {
    Some(index) => return sbcs_text(index, bytes)
    None => ()
  }
  match @internal_encoding.iconv_alias_target(label) {
    Some(target) => label = target
    None => ()
  }
  match label {
    "ISO-8859-1" => return latin1_text(bytes)
    "UTF-16LE" => return utf16_explicit_text(bytes, false)
    "UTF-16BE" => return utf16_explicit_text(bytes, true)
    "CESU-8" => return cesu8_text(bytes)
    "UTF-32" => return utf32_auto_text(bytes)
    "UTF-32LE" => return utf32_explicit_text(bytes, false)
    "UTF-32BE" => return utf32_explicit_text(bytes, true)
    "UTF-16" => return utf16_auto_text(bytes)
    "UTF-7" => return utf7_text(bytes, false)
    "UTF-7-IMAP" => return utf7_text(bytes, true)
    _ => ()
  }
  let start = bom_skip(bytes, label)
  let data : Array[Byte] = []
  let mut index = start
  while index < bytes.length() {
    data.push(bytes[index].to_byte())
    index += 1
  }
  let input = Bytes::from_array(data)
  let decoded = if label == "UTF-8" {
    @internal_encoding.decode(input, "UTF-8")
  } else {
    @internal_encoding.decode(input, label)
  }
  match decoded {
    Ok(text) => text
    Err(_) => response_decode_utf8_lossy(bytes)
  }
}

///|
fn normalize_charset_label(text : String) -> String {
  let mut value = text.trim().to_owned().to_lower()
  if value.has_prefix("\"") && value.has_suffix("\"") && value.length() >= 2 {
    value = value[1:value.length() - 1].to_owned()
  }
  match value {
    "" | "utf8" | "utf-8" | "65001" => "UTF-8"
    "utf16le" | "utf-16le" | "1200" => "UTF-16LE"
    "utf16be" | "utf-16be" | "1201" => "UTF-16BE"
    "shift_jis" | "shift-jis" | "sjis" | "932" => "Shift_JIS"
    "gbk" | "936" => "GBK"
    "euc-kr" | "949" => "EUC-KR"
    "big5" | "950" => "Big5"
    "874" | "windows-874" | "cp874" | "win874" | "windows874" => "windows874"
    "1250" | "cp1250" | "win1250" | "windows-1250" => "windows1250"
    "1251" | "cp1251" | "win1251" | "windows-1251" => "windows1251"
    "1252" | "cp1252" | "win1252" | "windows-1252" => "windows1252"
    "1253" | "cp1253" | "win1253" | "windows-1253" => "windows1253"
    "1254" | "cp1254" | "win1254" | "windows-1254" => "windows1254"
    "1255" | "cp1255" | "win1255" | "windows-1255" => "windows1255"
    "1256" | "cp1256" | "win1256" | "windows-1256" => "windows1256"
    "1257" | "cp1257" | "win1257" | "windows-1257" => "windows1257"
    "1258" | "cp1258" | "win1258" | "windows-1258" => "windows1258"
    "latin1" | "latin-1" | "iso-8859-1" | "iso8859-1" | "28591" => "ISO-8859-1"
    "ascii" | "us-ascii" | "us_ascii" => "US-ASCII"
    "cesu8" | "cesu-8" => "CESU-8"
    "binary" => "ISO-8859-1"
    "base64" => "BASE64"
    "hex" => "HEX"
    "20866" | "koi8-r" | "koi8r" => "koi8r"
    "21866" | "koi8-u" | "koi8u" => "koi8u"
    _ => value
  }
}

///|
fn latin1_text(bytes : Array[Int32]) -> String {
  let builder = StringBuilder(capacity=bytes.length())
  for byte in bytes {
    builder.write_char(Int32::unsafe_to_char(byte & 0xFF))
  }
  builder.to_string()
}

///|
fn ascii_text(bytes : Array[Int32]) -> String {
  let builder = StringBuilder(capacity=bytes.length())
  for byte in bytes {
    if byte >= 0 && byte <= 0x7F {
      builder.write_char(Int32::unsafe_to_char(byte))
    } else {
      builder.write_char('\u{FFFD}')
    }
  }
  builder.to_string()
}

///|
fn hex_text(bytes : Array[Int32]) -> String {
  let digits = "0123456789abcdef"
  let builder = StringBuilder(capacity=bytes.length() * 2)
  for byte in bytes {
    let value = byte & 0xFF
    let high = (value >> 4) & 0xF
    let low = value & 0xF
    builder.write_string(digits[high:high + 1].to_owned())
    builder.write_string(digits[low:low + 1].to_owned())
  }
  builder.to_string()
}

///|
fn bom_skip(bytes : Array[Int32], label : String) -> Int32 {
  if label == "UTF-8" &&
    bytes.length() >= 3 &&
    bytes[0] == 0xEF &&
    bytes[1] == 0xBB &&
    bytes[2] == 0xBF {
    3
  } else if label == "UTF-16LE" &&
    bytes.length() >= 2 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xFE {
    2
  } else if label == "UTF-16BE" &&
    bytes.length() >= 2 &&
    bytes[0] == 0xFE &&
    bytes[1] == 0xFF {
    2
  } else {
    0
  }
}
