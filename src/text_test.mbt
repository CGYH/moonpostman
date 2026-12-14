///|
test "counts code points of ascii text" {
  inspect(@src.count_code_points("abc"), content="3")
  inspect(@src.count_code_points("a-b-c-d"), content="7")
}

///|
test "counts code points of bmp text" {
  inspect(@src.count_code_points("集合"), content="2")
  inspect(@src.count_code_points("a集合b"), content="4")
}

///|
test "counts a supplementary character as one code point" {
  inspect(@src.count_code_points("🌙"), content="1")
  inspect(@src.count_code_points("a🌙b"), content="3")
  assert_eq("a🌙b".length(), 4)
}

///|
test "empty text has no code points" {
  inspect(@src.count_code_points(""), content="0")
}

///|
test "ascii detection ignores empty and non-ascii text" {
  assert_true(@src.is_ascii(""))
  assert_true(@src.is_ascii("plain ascii 42"))
  assert_false(@src.is_ascii("集合"))
  assert_false(@src.is_ascii("caf\u{00E9}"))
  assert_false(@src.is_ascii("🌙"))
}
