///|
test "header construction preserves null zero system and invalid key" {
  let null_value = @request.Header::new(
    Json::object({ "key": Json::string("name"), "value": Json::null() }),
  )
  assert_eq(
    null_value.to_json(),
    Json::object({ "key": Json::string("name"), "value": Json::null() }),
  )
  let zero = @request.Header::new(
    Json::object({ "key": Json::string("name"), "value": Json::number(0) }),
  )
  assert_eq(zero.value(), Some(Json::number(0)))
  let system = @request.Header::new(
    Json::object({
      "key": Json::string("name"),
      "value": Json::string("value"),
      "system": Json::boolean(true),
    }),
  )
  assert_eq(system.system(), Some(Json::boolean(true)))
  let invalid = @request.Header::new(
    Json::object({ "key": Json::null(), "value": Json::string("value") }),
  )
  assert_eq(invalid.key(), "")
}

///|
test "header parses single and multiline with trimming" {
  let single = @request.Header::parse_single(
    "\tDate: Mon, 25 Jul 2016 13:11:41 GMT\n\n",
  )
  assert_eq(single.get("key"), Some(Json::string("Date")))
  assert_eq(
    single.get("value"),
    Some(Json::string("Mon, 25 Jul 2016 13:11:41 GMT")),
  )
  let no_value = @request.Header::parse_single("novalue")
  assert_eq(no_value.get("key"), Some(Json::string("novalue")))
  assert_eq(no_value.get("value"), Some(Json::string("")))
  let many = @request.Header::parse("name1: value1\r\nname2: value2")
  assert_eq(many.length(), 2)
  assert_eq(many[0].stringify(), "{\"key\":\"name1\",\"value\":\"value1\"}")
}

///|
test "header list unparse content size and disabled" {
  let list = @request.HeaderList::parse("Accept: *\nContent-Type: text/html")
  assert_eq(list.count(), 2)
  assert_eq(list.to_string(), "Accept: *\r\nContent-Type: text/html\r\n")
  assert_eq(list.content_size(), 36)
  assert_eq(@request.HeaderList::new().content_size(), 0)
  let custom = @request.HeaderList::parse("name1: value1\nname2: value2\n")
  assert_eq(custom.to_string(separator="\n"), "name1: value1\nname2: value2\n")
}

///|
test "header list skips disabled and handles missing key" {
  let list = @request.HeaderList::from_json([
    Json::object({ "value": Json::string("bar") }),
    Json::object({
      "key": Json::string("foo"),
      "value": Json::string("bar"),
      "disabled": Json::boolean(true),
    }),
  ])
  assert_eq(list.content_size(), 7)
  assert_eq(list.to_string(), ": bar\r\n")
}

///|
test "header to string and json round trip" {
  let header = @request.Header::from_text(
    "Content-Type: application/json\nAuthorization: Hawk id=\"dh37fgj492je\"",
  )
  assert_eq(
    header.to_string(),
    "Content-Type: application/json\nAuthorization: Hawk id=\"dh37fgj492je\"",
  )
  let parsed = @request.Header::new(header.to_json())
  assert_eq(parsed.to_json(), header.to_json())
}

///|
test "header create variants system strings and json metadata" {
  assert_eq(
    @request.Header::from_text("Mon, 25 Jul 2016 13:11:41 GMT", name="Date").to_json(),
    Json::object({
      "key": Json::string("Date"),
      "value": Json::string("Mon, 25 Jul 2016 13:11:41 GMT"),
    }),
  )
  assert_eq(
    @request.Header::from_text("name: my: value:is this").to_string(),
    "name: my: value:is this",
  )
  let system = @request.Header::new(
    Json::object({
      "key": Json::string("name"),
      "value": Json::string("value"),
      "system": Json::string("system"),
    }),
  )
  assert_eq(system.system(), Some(Json::string("system")))
  match system.to_json() {
    Json::Object(fields) =>
      assert_eq(fields.get("system"), Some(Json::string("system")))
    _ => abort("header JSON must be an object")
  }
  let description = @request.Header::new(
    Json::object({
      "key": Json::string("name"),
      "value": Json::string("value"),
      "description": Json::string("docs"),
    }),
  )
  match description.to_json() {
    Json::Object(fields) =>
      assert_eq(
        fields.get("description"),
        Some(
          Json::object({
            "content": Json::string("docs"),
            "type": Json::string("text/plain"),
          }),
        ),
      )
    _ => abort("header JSON must be an object")
  }
}

///|
test "header list loads strings objects and plain object values" {
  let strings = @request.HeaderList::from_json([
    Json::string("name1:value1"),
    Json::string("name2:value2"),
  ])
  assert_eq(
    strings.to_json(),
    Json::array([
      Json::object({
        "key": Json::string("name1"),
        "value": Json::string("value1"),
      }),
      Json::object({
        "key": Json::string("name2"),
        "value": Json::string("value2"),
      }),
    ]),
  )
  let objects = @request.HeaderList::from_json([
    Json::object({
      "key": Json::string("name1"),
      "value": Json::string("value1"),
    }),
    Json::object({
      "key": Json::string("name2"),
      "value": Json::string("value2"),
    }),
  ])
  assert_eq(objects.to_json(), strings.to_json())
  let plain = @request.HeaderList::from_object(
    Map([("name1", Json::string("value1")), ("name2", Json::string(""))]),
  )
  assert_eq(plain.count(), 2)
  assert_eq(plain.one("NAME2").unwrap().value(), Some(Json::string("")))
  assert_eq(plain.to_string(), "name1: value1\r\nname2: \r\n")
}

///|
test "header parse keeps first line and ignores folded continuation" {
  let parsed = @request.Header::parse(
    "X-Long: first\r\n second\r\n\tthird\r\n: no-key\r\nBad Key: value\r\nNoColon\r\nX-Empty:   \r\n",
  )
  assert_eq(parsed.length(), 2)
  assert_eq(
    parsed[0],
    Json::object({
      "key": Json::string("X-Long"),
      "value": Json::string("first"),
    }),
  )
  assert_eq(
    parsed[1],
    Json::object({ "key": Json::string("X-Empty"), "value": Json::string("") }),
  )
}

///|
test "header unparse handles empty list and utf16 content size" {
  assert_eq(@request.Header::unparse([]), "")
  assert_eq(@request.Header::unparse([], separator="\n"), "")
  let unicode = @request.HeaderList::from_json([
    Json::object({
      "key": Json::string("X-Test"),
      "value": Json::string("郵差"),
    }),
  ])
  assert_eq(unicode.to_string(), "X-Test: 郵差\r\n")
  assert_eq(unicode.content_size(), 12)
}

///|
test "header string constructor create update and single unparse match sdk" {
  let constructed = @request.Header::new(Json::string("X-Test: a:b:c"))
  assert_eq(constructed.key(), "X-Test")
  assert_eq(constructed.value(), Some(Json::string("a:b:c")))
  assert_eq(constructed.to_string(), "X-Test: a:b:c")
  assert_eq(@request.Header::unparse_single(constructed), "X-Test: a:b:c")
  let named = @request.Header::create(
    Json::string("Mon, 25 Jul 2016 13:11:41 GMT"),
    name="Date",
  )
  assert_eq(named.key(), "Date")
  assert_eq(named.value(), Some(Json::string("Mon, 25 Jul 2016 13:11:41 GMT")))
  assert_eq(
    @request.Header::create(Json::string("name:value")).to_string(),
    "name: value",
  )
  constructed.update(Json::string("Y: w"))
  assert_eq(constructed.key(), "")
  assert_eq(constructed.value(), Some(Json::string("")))
  let folded = @request.Header::parse("X: first\r\n second\r\nY: z")
  assert_eq(folded.length(), 2)
  assert_eq(
    folded[0],
    Json::object({ "key": Json::string("X"), "value": Json::string("first") }),
  )
  assert_eq(
    folded[1],
    Json::object({ "key": Json::string("Y"), "value": Json::string("z") }),
  )
  let without_value = @request.Header::parse_single("X-Test")
  assert_eq(without_value.get("key"), Some(Json::string("X-Test")))
  assert_eq(without_value.get("value"), Some(Json::string("")))
}

///|
test "header description metadata and parent helpers share the property base" {
  let header = @request.Header::new(
    Json::object({ "key": Json::string("X"), "value": Json::string("1") }),
  )
  header.describe("updated", type_="text/plain")
  match @property.json_object_get(header.to_json(), "description") {
    Some(Json::Object(fields)) => {
      assert_eq(fields.get("content"), Some(Json::string("updated")))
      assert_eq(fields.get("type"), Some(Json::string("text/plain")))
    }
    _ => abort("header description must serialize")
  }
  assert_eq(header.meta(keys=["missing"]).length(), 0)
  let list = @request.HeaderList::new()
  header.set_parent(list)
  assert_true(header.parent() is Some(_))
  assert_true(header.find_parent_containing(fn(_owner) { true }) is Some(_))
}
