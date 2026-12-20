///|
test "empty object and empty array" {
  let empty_object : Json = Json::object({})
  let empty_array : Json = Json::array([])
  inspect(@src.canonical_json(empty_object), content="{}")
  inspect(@src.canonical_json(empty_array), content="[]")
}

///|
test "object members are sorted by key, not by insertion order" {
  let ascending : Json = Json::object({
    "alpha": Json::number(1.0),
    "beta": Json::number(2.0),
  })
  let descending : Json = Json::object({
    "beta": Json::number(2.0),
    "alpha": Json::number(1.0),
  })
  inspect(@src.canonical_json(ascending), content="{\"alpha\":1,\"beta\":2}")
  inspect(@src.canonical_json(descending), content="{\"alpha\":1,\"beta\":2}")
  assert_eq(@src.canonical_json(ascending), @src.canonical_json(descending))
}

///|
test "keys are ordered by UTF-16 code unit" {
  let value : Json = Json::object({
    "b": Json::number(1.0),
    "a": Json::number(2.0),
    "B": Json::number(3.0),
  })
  inspect(@src.canonical_json(value), content="{\"B\":3,\"a\":2,\"b\":1}")
}

///|
test "parse_json reports malformed documents" {
  let malformed = Ok(@src.parse_json("{not-json")) catch { error => Err(error) }
  assert_true(malformed is Err(_))
}

///|
test "nested objects and arrays are canonicalized at every level" {
  let value : Json = Json::object({
    "items": Json::array([
      Json::string("first"),
      Json::object({ "z": Json::boolean(true), "a": Json::null() }),
    ]),
    "meta": Json::object({ "version": Json::string("2.1.0") }),
  })
  inspect(
    @src.canonical_json(value),
    content="{\"items\":[\"first\",{\"a\":null,\"z\":true}],\"meta\":{\"version\":\"2.1.0\"}}",
  )
}

///|
test "scalars keep the core serialization" {
  let scalars : Array[Json] = [
    Json::null(),
    Json::boolean(true),
    Json::boolean(false),
    Json::number(0.0),
    Json::number(1.0),
    Json::number(1.5),
    Json::number(0.1 + 0.2),
    Json::string("plain"),
  ]
  for scalar in scalars {
    assert_eq(@src.canonical_json(scalar), scalar.stringify())
  }
}

///|
test "numbers keep an explicit literal representation" {
  let value : Json = Json::number(1.0, repr="1.0000000000000000000e100")
  inspect(@src.canonical_json(value), content="1.0000000000000000000e100")
}

///|
test "keys are escaped like JSON strings" {
  let value : Json = Json::object({ "say \"hi\"": Json::number(1.0) })
  inspect(@src.canonical_json(value), content="{\"say \\\"hi\\\"\":1}")
}

///|
test "values keep escapes and non-ascii text" {
  let value : Json = Json::object({
    "escapes": Json::string("line\nbreak\ttab\u{0001}ctrl"),
    "unicode": Json::string("集合 🌙"),
  })
  inspect(
    @src.canonical_json(value),
    content="{\"escapes\":\"line\\nbreak\\ttab\\u0001ctrl\",\"unicode\":\"集合 🌙\"}",
  )
}

///|
test "repeated encoding is byte-identical" {
  let value : Json = Json::object({
    "schema": Json::string(@src.collection_schema_url),
    "info": Json::object({
      "name": Json::string("baseline"),
      "version": Json::string("1.0.0"),
      "ids": Json::array([Json::string("b"), Json::string("a")]),
    }),
  })
  let first = @src.canonical_json(value)
  for _ in 0..<50 {
    assert_eq(@src.canonical_json(value), first)
  }
}

///|
test "canonical text parses back to an equal value" {
  let original : Json = Json::object({
    "id": Json::string("a-1"),
    "folders": Json::array([Json::object({ "name": Json::string("集合") })]),
    "count": Json::number(3.0),
    "enabled": Json::boolean(false),
  })
  let text = @src.canonical_json(original)
  let parsed = @json.parse(text) catch {
    error => abort("canonical text did not parse: \{error}")
  }
  assert_eq(parsed, original)
  assert_eq(@src.canonical_json(parsed), text)
}
