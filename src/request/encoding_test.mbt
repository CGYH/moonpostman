///|
test "encoding utilities cover upstream base64 and byte string conversions" {
  assert_eq(
    @request.base64_encode(utf8_test_bytes("randomString")),
    "cmFuZG9tU3RyaW5n",
  )
  assert_eq(@request.base64_encode(utf8_test_bytes("random")), "cmFuZG9t")
  assert_eq(@request.base64_encode([]), "")
  assert_eq(@request.base64_encode([0x61]), "YQ==")
  assert_eq(@request.base64_encode_string("randomString"), "cmFuZG9tU3RyaW5n")
  assert_eq(@request.base64_encode_string(""), "")
  assert_eq(@request.base64_encode_string("你"), "5L2g")
  assert_eq(@request.base64_encode_array_buffer([0x61]), "YQ==")
  assert_eq(@request.base64_encode_array_buffer([]), "")
  assert_eq(@request.decode_utf8(utf8_test_bytes("random")), Some("random"))
  assert_eq(@request.decode_utf8([]), Some(""))
  assert_eq(@request.base64_decode("cmFuZG9t"), Some(utf8_test_bytes("random")))
}

///|
fn utf8_test_bytes(text : String) -> Array[Int32] {
  let result : Array[Int32] = []
  for ch in text {
    result.push(ch.to_int())
  }
  result
}

///|
test "encoding utilities cover percent and unknown token preservation" {
  assert_eq(@request.percent_encode_component("hello world"), "hello%20world")
  assert_eq(@request.percent_decode("hello%20world"), Some("hello world"))
  assert_eq(@request.percent_decode("%E0%A4%A"), None)
  let variables = @variable.VariableList::new()
  assert_eq(
    variables.replace("{{$notADynamicVariable}}"),
    "{{$notADynamicVariable}}",
  )
}

///|
test "percent encoding avoids double encoding and normalizes malformed input" {
  assert_eq(@request.percent_encode_component("hello%20world"), "hello%20world")
  assert_eq(@request.percent_encode_component("hello%2fworld"), "hello%2Fworld")
  assert_eq(@request.percent_encode_component("%E0%A4%A"), "%25E0%25A4%25A")
  assert_eq(@request.percent_encode_component("100%"), "100%25")
  assert_eq(@request.percent_encode_component("a b&c=d#e"), "a%20b%26c%3Dd%23e")
  assert_eq(@request.percent_encode_component("郵差"), "%E9%83%B5%E5%B7%AE")
}

///|
test "T1 util nodeIt string and empty ArrayBuffer equivalents" {
  assert_eq(@request.base64_encode_string("random"), "cmFuZG9t")
  assert_eq(@request.base64_encode_array_buffer([]), "")
}
