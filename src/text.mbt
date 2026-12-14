///|
/// Counts the Unicode code points of `text`.
///
/// MoonBit strings are UTF-16, so `String::length` counts code units: a
/// supplementary character such as U+1F319 takes two units but one code point.
/// Every low surrogate (U+DC00..U+DFFF) is skipped, which gives the code point
/// count for well-formed strings.
pub fn count_code_points(text : String) -> Int32 {
  let mut count = 0
  for unit in text.code_units() {
    if unit >= 0xDC00 && unit <= 0xDFFF {
      continue
    }
    count += 1
  }
  count
}

///|
/// Returns whether every code unit of `text` lies in the ASCII range.
pub fn is_ascii(text : String) -> Bool {
  for unit in text.code_units() {
    if unit > 0x7F {
      return false
    }
  }
  true
}
