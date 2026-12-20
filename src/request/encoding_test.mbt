///|
test "encoding utilities cover upstream base64 and byte string conversions" {
  assert_eq(
    @request.base64_encode(utf8_test_bytes("randomString")),
    "cmFuZG9tU3RyaW5n",
  )
  assert_eq(@request.base64_encode(utf8_test_bytes("random")), "cmFuZG9t")
  assert_eq(@request.base64_encode([]), "")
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
test "encoding utilities cover percent and dynamic token preservation" {
  assert_eq(@request.percent_encode_component("hello world"), "hello%20world")
  assert_eq(@request.percent_decode("hello%20world"), Some("hello world"))
  assert_eq(@request.percent_decode("%E0%A4%A"), None)
  let variables = @variable.VariableList::new()
  assert_eq(
    variables.replace("{{$randomInt}}/{{$guid}}"),
    "{{$randomInt}}/{{$guid}}",
  )
}
