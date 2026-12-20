///|
test "query param null string and system semantics" {
  let null_param = @request.QueryParam::new(
    Json::object({ "key": Json::null(), "value": Json::null() }),
  )
  assert_eq(null_param.to_string(), "")
  assert_eq(null_param.value_of(), "")
  let string_param = @request.QueryParam::from_text("foo=bar")
  assert_eq(string_param.value_of(), "bar")
  let system = @request.QueryParam::new(
    Json::object({
      "key": Json::string("foo"),
      "value": Json::string("bar"),
      "system": Json::boolean(false),
    }),
  )
  assert_eq(system.system(), Some(Json::boolean(false)))
}

///|
test "query param parse preserves null empty and duplicate cases" {
  let parsed = @request.QueryParam::parse("a=b&c=&d=e")
  assert_eq(parsed.length(), 3)
  assert_eq(parsed[1].stringify(), "{\"key\":\"c\",\"value\":\"\"}")
  let missing = @request.QueryParam::parse("a=b&c")
  assert_eq(missing[1].stringify(), "{\"key\":\"c\",\"value\":null}")
  let empty = @request.QueryParam::parse("a=b&&")
  assert_eq(empty[1].stringify(), "{\"key\":null,\"value\":null}")
  assert_eq(empty[2].stringify(), "{\"key\":\"\",\"value\":null}")
}

///|
test "query param unparse encodes reserved characters but not variables" {
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("={{=}}=")),
      Some(Json::string("={{&=#}}=")),
    ),
    "%3D{{=}}%3D=={{&=#}}=",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("#{{#&#}}#")),
      Some(Json::string("{{&}}")),
    ),
    "%23{{#&#}}%23={{&}}",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::null()),
      Some(Json::string("& #")),
    ),
    "=%26 %23",
  )
  assert_eq(
    @request.QueryParam::unparse_single(Some(Json::string("foo")), None),
    "foo",
  )
  assert_eq(
    @request.QueryParam::unparse_single(None, Some(Json::string("foo"))),
    "=foo",
  )
}

///|
test "query param unparse skips only strictly disabled" {
  let params = [
    @request.QueryParam::new(
      Json::object({ "key": Json::string("a"), "value": Json::string("b") }),
    ),
    @request.QueryParam::new(
      Json::object({
        "key": Json::string("c"),
        "value": Json::string("d"),
        "disabled": Json::boolean(true),
      }),
    ),
    @request.QueryParam::new(
      Json::object({
        "key": Json::string("e"),
        "value": Json::string("f"),
        "disabled": Json::number(1),
      }),
    ),
  ]
  assert_eq(@request.QueryParam::unparse(params), "a=b&e=f")
  let object = Map([("a", Json::string("a")), ("b", Json::string("b"))])
  assert_eq(@request.QueryParam::unparse_object(object), "a=a&b=b")
}

///|
test "form param defaults metadata and file value omission" {
  let empty = @request.FormParam::new(Json::object({}))
  assert_eq(
    empty.to_json(),
    Json::object({ "key": Json::string(""), "value": Json::string("") }),
  )
  let text = @request.FormParam::new(
    Json::object({
      "key": Json::string("foo"),
      "value": Json::string("bar"),
      "type": Json::string("text"),
      "contentType": Json::string("application/json"),
    }),
  )
  assert_eq(text.to_string(), "foo=bar")
  assert_eq(text.content_type(), Some(Json::string("application/json")))
  let file = @request.FormParam::new(
    Json::object({
      "key": Json::string("foo"),
      "value": Json::object({}),
      "type": Json::string("file"),
      "src": Json::string("fileSrc"),
    }),
  )
  match file.to_json() {
    Json::Object(members) => assert_false(members.contains("value"))
    _ => abort("file param must be an object")
  }
}

///|
test "request body raw urlencoded formdata and graphql" {
  let raw = @request.RequestBody::from_text("foo")
  assert_eq(raw.mode(), Some("raw"))
  assert_eq(raw.to_string(), "foo")
  assert_false(raw.is_empty())
  let encoded = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("urlencoded"),
      "urlencoded": Json::string("alpha=foo&beta=bar"),
    }),
  )
  assert_eq(encoded.to_string(), "alpha=foo&beta=bar")
  assert_eq(encoded.urlencoded().unwrap().count(), 2)
  let form = @request.RequestBody::new(
    Json::object({ "mode": Json::string("formdata") }),
  )
  assert_eq(form.formdata().unwrap().count(), 0)
  assert_true(form.is_empty())
  let graphql = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("graphql"),
      "graphql": Json::object({
        "query": Json::string("query Test { hello }"),
        "operationName": Json::string("Test"),
        "variables": Json::string("{\"foo\":\"bar\"}"),
      }),
    }),
  )
  assert_false(graphql.is_empty())
  assert_eq(graphql.to_string(), "")
}

///|
test "request body file options disabled and invalid mode" {
  let file = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("file"),
      "file": Json::string("/tmp/file.txt"),
    }),
  )
  assert_eq(
    file.file(),
    Some(Json::object({ "src": Json::string("/tmp/file.txt") })),
  )
  assert_false(file.is_empty())
  let options = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("raw"),
      "raw": Json::string("Hello"),
      "options": Json::object({
        "raw": Json::object({ "contentType": Json::string("application/json") }),
      }),
      "disabled": Json::boolean(true),
    }),
  )
  assert_eq(
    options.options().unwrap().stringify(),
    "{\"raw\":{\"contentType\":\"application/json\"}}",
  )
  assert_eq(options.disabled(), Some(Json::boolean(true)))
  let invalid = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("random"),
      "raw": Json::string("raw body"),
    }),
  )
  assert_eq(invalid.mode(), Some("raw"))
  assert_eq(invalid.to_string(), "raw body")
}

///|
test "request body json round trip and non string file content" {
  let definition = Json::object({
    "mode": Json::string("formdata"),
    "formdata": Json::array([
      Json::object({ "key": Json::string("foo"), "value": Json::string("bar") }),
      Json::object({
        "key": Json::string("foo"),
        "src": Json::string("bar"),
        "type": Json::string("file"),
      }),
    ]),
  })
  let body = @request.RequestBody::new(definition)
  assert_eq(body.to_json(), definition)
  let file = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("file"),
      "file": Json::object({ "content": Json::object({}) }),
    }),
  )
  assert_eq(
    file.to_json(),
    Json::object({ "mode": Json::string("file"), "file": Json::object({}) }),
  )
}

///|
test "query param integrity matrix parses and unparses exactly" {
  let cases = [
    (
      "a=b&c", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"c\",\"value\":null}]",
    ),
    (
      "a=b&c=", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"c\",\"value\":\"\"}]",
    ),
    (
      "a=b&c&d=e", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"c\",\"value\":null},{\"key\":\"d\",\"value\":\"e\"}]",
    ),
    (
      "a=b&a=c", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"a\",\"value\":\"c\"}]",
    ),
    (
      "a=b&=cd", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"\",\"value\":\"cd\"}]",
    ),
    (
      "a=b&=&", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":\"\",\"value\":\"\"},{\"key\":\"\",\"value\":null}]",
    ),
    (
      "a=b&&c=d", "[{\"key\":\"a\",\"value\":\"b\"},{\"key\":null,\"value\":null},{\"key\":\"c\",\"value\":\"d\"}]",
    ),
  ]
  for item in cases {
    let (raw, expected) = item
    let definitions = @request.QueryParam::parse(raw)
    assert_eq(Json::array(definitions).stringify(), expected)
    let params = definitions.map(@request.QueryParam::new)
    assert_eq(@request.QueryParam::unparse(params), raw)
  }
}

///|
test "query param raw fixtures and reserved character matrix" {
  let raws = [
    "asdf=abab&yo=true&akshay={{something}}&something=bald", "this={{ensures}}&{{multiple}}replacements=work-{{fine}}&one=1&two=2",
    "x=foo bar",
  ]
  for raw in raws {
    let definitions = @request.QueryParam::parse(raw)
    assert_eq(definitions.length(), if raw == "x=foo bar" { 1 } else { 4 })
    assert_eq(
      @request.QueryParam::unparse(definitions.map(@request.QueryParam::new)),
      raw,
    )
  }
  assert_eq(
    @request.QueryParam::unparse_single(Some(Json::string("\"#&#\"")), None),
    "\"%23%26%23\"",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("{{&}} {{#}}")),
      Some(Json::string(" {{&}} ")),
    ),
    "{{&}} {{#}}= {{&}} ",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("{{===}}")),
      Some(Json::string("={{=}}=")),
    ),
    "{{===}}=={{=}}=",
  )
  assert_eq(
    @request.QueryParam::unparse_single(None, Some(Json::string("={{&=#}}="))),
    "=={{&=#}}=",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("foo")),
      Some(Json::string("")),
    ),
    "foo=",
  )
  assert_eq(
    @request.QueryParam::unparse_single(
      Some(Json::string("")),
      Some(Json::string("")),
    ),
    "=",
  )
}

///|
test "query param disabled matrix and null object values" {
  let definitions = [
    Json::object({ "key": Json::string("a"), "value": Json::string("b") }),
    Json::object({
      "key": Json::string("c"),
      "value": Json::string("d"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("e"),
      "value": Json::string("f"),
      "disabled": Json::number(1),
    }),
    Json::object({ "key": Json::string("g"), "value": Json::null() }),
  ]
  assert_eq(
    @request.QueryParam::unparse(definitions.map(@request.QueryParam::new)),
    "a=b&e=f&g",
  )
  let object = Map([("foo", Json::string("foo")), ("bar", Json::null())])
  assert_eq(@request.QueryParam::unparse_object(object), "foo=foo&bar")
}

///|
test "query param unparse official disabled fixture matrix" {
  let empty : Array[@request.QueryParam] = []
  assert_eq(@request.QueryParam::unparse(empty), "")
  let all_disabled = [
    Json::object({
      "key": Json::string("u"),
      "value": Json::string("v"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("w"),
      "value": Json::string("x"),
      "disabled": Json::boolean(true),
    }),
  ]
  assert_eq(
    @request.QueryParam::unparse(all_disabled.map(@request.QueryParam::new)),
    "",
  )
  let numeric_disabled_before_enabled = [
    Json::object({
      "key": Json::string("a"),
      "value": Json::string("b"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("c"),
      "value": Json::string("d"),
      "disabled": Json::number(1),
    }),
    Json::object({ "key": Json::string("e"), "value": Json::string("f") }),
  ]
  assert_eq(
    @request.QueryParam::unparse(
      numeric_disabled_before_enabled.map(@request.QueryParam::new),
    ),
    "c=d&e=f",
  )
  let numeric_disabled_middle = [
    Json::object({ "key": Json::string("a"), "value": Json::string("b") }),
    Json::object({
      "key": Json::string("c"),
      "value": Json::string("d"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("d"),
      "value": Json::string("e"),
      "disabled": Json::number(1),
    }),
    Json::object({ "key": Json::string("e"), "value": Json::string("f") }),
  ]
  assert_eq(
    @request.QueryParam::unparse(
      numeric_disabled_middle.map(@request.QueryParam::new),
    ),
    "a=b&d=e&e=f",
  )
  let mixed = [
    Json::object({ "key": Json::string("u"), "value": Json::string("v") }),
    Json::object({
      "key": Json::string("a"),
      "value": Json::string("b"),
      "disabled": Json::boolean(true),
    }),
    Json::object({ "key": Json::string("c"), "value": Json::string("d") }),
    Json::object({
      "key": Json::string("e"),
      "value": Json::string("f"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("g"),
      "value": Json::string("h"),
      "disabled": Json::number(1),
    }),
  ]
  assert_eq(
    @request.QueryParam::unparse(mixed.map(@request.QueryParam::new)),
    "u=v&c=d&g=h",
  )
  let numeric_disabled_last = [
    Json::object({ "key": Json::string("u"), "value": Json::string("v") }),
    Json::object({
      "key": Json::string("w"),
      "value": Json::string("x"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("y"),
      "value": Json::string("z"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("a"),
      "value": Json::string("b"),
      "disabled": Json::number(1),
    }),
  ]
  assert_eq(
    @request.QueryParam::unparse(
      numeric_disabled_last.map(@request.QueryParam::new),
    ),
    "u=v&a=b",
  )
  let only_numeric_disabled = [
    Json::object({
      "key": Json::string("a"),
      "value": Json::string("b"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("c"),
      "value": Json::string("d"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("e"),
      "value": Json::string("f"),
      "disabled": Json::boolean(true),
    }),
    Json::object({
      "key": Json::string("g"),
      "value": Json::string("h"),
      "disabled": Json::number(1),
    }),
  ]
  assert_eq(
    @request.QueryParam::unparse(
      only_numeric_disabled.map(@request.QueryParam::new),
    ),
    "g=h",
  )
}

///|
test "form param complete json metadata and empty file value" {
  let definition = Json::object({
    "key": Json::string("foo"),
    "src": Json::string("fileSrc"),
    "type": Json::string("file"),
    "fileName": Json::string("file.txt"),
    "contentType": Json::string("application/json"),
  })
  assert_eq(@request.FormParam::new(definition).to_json(), definition)
  let empty_file = @request.FormParam::new(
    Json::object({
      "key": Json::string("foo"),
      "value": Json::string(""),
      "type": Json::string("file"),
    }),
  )
  assert_eq(
    empty_file.to_json(),
    Json::object({ "key": Json::string("foo"), "type": Json::string("file") }),
  )
  assert_eq(@request.FormParam::new(Json::object({})).content_type(), None)
}

///|
test "request body updates valid invalid and clears optional fields" {
  let body = @request.RequestBody::new(Json::object({}))
  body.update(Json::string("foo"))
  assert_eq(body.mode(), Some("raw"))
  assert_eq(body.to_string(), "foo")
  body.update(Json::array([]))
  assert_eq(body.to_string(), "foo")
  body.update(Json::number(2))
  assert_eq(body.to_string(), "foo")
  body.update(
    Json::object({
      "mode": Json::string("formdata"),
      "formdata": Json::array([
        Json::object({
          "key": Json::string("foo"),
          "value": Json::string("bar"),
        }),
      ]),
    }),
  )
  assert_eq(body.mode(), Some("formdata"))
  assert_eq(body.formdata().unwrap().count(), 1)
  assert_true(body.urlencoded() is None)
  body.update(Json::object({ "mode": Json::string("raw") }))
  assert_eq(body.to_string(), "")
  assert_true(body.formdata() is None)
  body.update(
    Json::object({
      "mode": Json::string("raw"),
      "raw": Json::string("foo"),
      "disabled": Json::boolean(true),
      "options": Json::object({
        "raw": Json::object({ "contentType": Json::string("application/json") }),
      }),
    }),
  )
  assert_eq(body.disabled(), Some(Json::boolean(true)))
  body.update(
    Json::object({
      "mode": Json::string("raw"),
      "raw": Json::string("foo"),
      "disabled": Json::boolean(false),
    }),
  )
  assert_eq(body.disabled(), Some(Json::boolean(false)))
  assert_eq(body.options(), None)
}

///|
test "request body graphql variables object and unknown fields removed" {
  let body = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("graphql"),
      "graphql": Json::object({
        "query": Json::string("query Test { hello }"),
        "operationName": Json::string("Test"),
        "variables": Json::object({ "foo": Json::string("bar") }),
        "unknown": Json::string("discard"),
      }),
    }),
  )
  assert_eq(
    body.graphql(),
    Some(
      Json::object({
        "query": Json::string("query Test { hello }"),
        "operationName": Json::string("Test"),
        "variables": Json::object({ "foo": Json::string("bar") }),
      }),
    ),
  )
  assert_false(body.is_empty())
  assert_eq(body.to_string(), "")
}

///|
test "request body empty matrix and file truthiness" {
  assert_true(@request.RequestBody::new(Json::object({})).is_empty())
  for
    definition in [
      Json::object({ "mode": Json::string("raw"), "raw": Json::string("") }),
      Json::object({
        "mode": Json::string("formdata"),
        "formdata": Json::array([]),
        "raw": Json::string("something"),
      }),
      Json::object({
        "mode": Json::string("urlencoded"),
        "formdata": Json::array([]),
      }),
      Json::object({ "mode": Json::string("file") }),
      Json::object({ "mode": Json::string("file"), "file": Json::object({}) }),
      Json::object({
        "mode": Json::string("file"),
        "file": Json::object({
          "src": Json::string(""),
          "content": Json::string(""),
        }),
      }),
      Json::object({ "mode": Json::string("graphql") }),
    ] {
    assert_true(
      @request.RequestBody::new(definition).is_empty(),
      msg=definition.stringify(),
    )
  }
  for
    definition in [
      Json::object({ "mode": Json::string("raw"), "raw": Json::string("yo") }),
      Json::object({
        "mode": Json::string("file"),
        "file": Json::object({ "src": Json::string("/somewhere/file.txt") }),
      }),
      Json::object({
        "mode": Json::string("file"),
        "file": Json::object({ "content": Json::string("asjdhkashd") }),
      }),
      Json::object({
        "mode": Json::string("urlencoded"),
        "urlencoded": Json::array([
          Json::object({
            "key": Json::string("haha"),
            "value": Json::object({ "some": Json::string("random") }),
          }),
        ]),
      }),
      Json::object({
        "mode": Json::string("graphql"),
        "graphql": Json::object({ "query": Json::string("{ foo }") }),
      }),
    ] {
    assert_false(@request.RequestBody::new(definition).is_empty())
  }
}

///|
test "request body form object conversion and arbitrary mode" {
  let body = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("formdata"),
      "formdata": Json::array([
        Json::object({
          "key": Json::string("hiya"),
          "value": Json::string("heyo"),
        }),
        Json::object({
          "key": Json::string("alpha"),
          "value": Json::string("beta"),
        }),
      ]),
      "raw": Json::string("abhijitkane"),
      "urlencoded": Json::array([
        Json::object({
          "key": Json::string("haha"),
          "value": Json::string("somevalue"),
        }),
      ]),
      "file": Json::object({
        "src": Json::string("/somewhere/in/the/file/system"),
      }),
    }),
  )
  let values = body.formdata().unwrap().to_object()
  assert_eq(values.get("hiya"), Some(Json::string("heyo")))
  assert_eq(values.get("alpha"), Some(Json::string("beta")))
  assert_eq(body.to_string(), "")
  body.set_mode("urlencoded")
  assert_eq(body.to_string(), "haha=somevalue")
  body.set_mode("random")
  assert_eq(body.to_string(), "")
  body.set_mode("file")
  assert_eq(body.to_string(), "")
}

///|
test "request body empty string urlencoded and file content serialization" {
  let encoded = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("urlencoded"),
      "urlencoded": Json::string(""),
    }),
  )
  assert_true(encoded.urlencoded() is None)
  assert_true(encoded.is_empty())
  let content = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("file"),
      "file": Json::object({
        "src": Json::string("fileSrc"),
        "content": Json::string("foo"),
      }),
    }),
  )
  assert_eq(
    content.to_json(),
    Json::object({
      "mode": Json::string("file"),
      "file": Json::object({
        "src": Json::string("fileSrc"),
        "content": Json::string("foo"),
      }),
    }),
  )
}

///|
test "query param preserves strict disabled value through list and json" {
  let param = @request.QueryParam::new(
    Json::object({
      "key": Json::string("a"),
      "value": Json::string("b"),
      "disabled": Json::number(1),
    }),
  )
  assert_true(param.disabled())
  assert_false(param.strictly_disabled())
  assert_eq(param.to_string(), "a=b")
  match param.to_json() {
    Json::Object(fields) =>
      assert_eq(fields.get("disabled"), Some(Json::number(1)))
    _ => abort("query parameter JSON must be an object")
  }
}

///|
test "request body owns parameter lists and normalises raw falsy values" {
  let body = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("raw"),
      "raw": Json::number(0),
      "formdata": Json::array([
        Json::object({
          "key": Json::string("foo"),
          "value": Json::string("bar"),
        }),
      ]),
    }),
  )
  assert_eq(body.raw(), Some(Json::string("")))
  assert_eq(body.to_string(), "")
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(body.formdata().unwrap()).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(body),
  )
  body.update(Json::object({ "mode": Json::string("raw") }))
  assert_true(body.formdata() is None)
  assert_true(body.file() is None)
  assert_true(body.graphql() is None)
}
