///|
fn iconv_base64_value(c : Int32) -> Int32 {
  if c >= 65 && c <= 90 {
    c - 65
  } else if c >= 97 && c <= 122 {
    c - 71
  } else if c >= 48 && c <= 57 {
    c + 4
  } else if c == 43 {
    62
  } else {
    63
  }
}

///|
// Read one complete reference-trie entry without allocating decoded tables.
pub fn iconv_dbcs_value(codec : Int32, node : Int32, byte : Int32) -> Int32 {
  let row = iconv_dbcs_rows[iconv_dbcs_tries[codec][node]]
  let offset = byte * 4
  let mut value = 0
  for i in offset..<(offset + 4) {
    value = (value << 6) | iconv_base64_value(row.get(i).unwrap().to_int())
  }
  value - 2048
}

///|
pub fn iconv_dbcs_sequence(codec : Int32, index : Int32) -> Array[Int32] {
  iconv_dbcs_sequences[codec][index]
}

///|
pub fn iconv_gb18030_scalar(pointer : Int32) -> Int32 {
  let mut lo = 0
  let mut hi = iconv_gb_pointers.length()
  while lo + 1 < hi {
    let mid = lo + (hi - lo) / 2
    if iconv_gb_pointers[mid] <= pointer {
      lo = mid
    } else {
      hi = mid
    }
  }
  iconv_gb_scalars[lo] + pointer - iconv_gb_pointers[lo]
}
