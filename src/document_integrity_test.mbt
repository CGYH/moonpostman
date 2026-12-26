///|
fn integrity_field(value : Json, key : String) -> Json? {
  match value {
    Json::Object(fields) => fields.get(key)
    _ => None
  }
}

///|
fn integrity_text(value : Json, key : String) -> String? {
  match integrity_field(value, key) {
    Some(Json::String(text)) => Some(text)
    _ => None
  }
}

///|
fn integrity_read(text : String) -> Json {
  @src.parse_json(text) catch {
    _ => abort("invalid test JSON")
  }
}

///|
test "cleared auth values stay absent on export and after replacement" {
  let auth = @request.RequestAuth::new(
    integrity_read(
      "{\"type\":\"basic\",\"basic\":[{\"key\":\"username\",\"value\":\"alice\"}],\"bearer\":[{\"key\":\"token\",\"value\":\"DUMMY-REMOVED\"}]}",
    ),
  )
  auth.clear("bearer")
  assert_eq(integrity_field(auth.to_json(), "bearer"), None)
  assert_eq(auth.selected_type(), Some("basic"))
  auth.select(
    "bearer",
    definition=integrity_read("{\"token\":\"replacement\"}"),
  )
  assert_eq(integrity_text(auth.to_json(), "type"), Some("bearer"))
  assert_true(!auth.to_json().stringify().contains("DUMMY-REMOVED"))
  assert_true(auth.to_json().stringify().contains("replacement"))
}

///|
test "cleared inactive auth does not return through collection round trip" {
  let collection = @request.Collection::new(
    integrity_read(
      "{\"info\":{\"_postman_id\":\"c\",\"name\":\"audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[{\"id\":\"i\",\"request\":{\"auth\":{\"type\":\"basic\",\"bearer\":[{\"key\":\"token\",\"value\":\"DUMMY-REMOVED\"}]},\"url\":\"https://example.com\"}}]}",
    ),
  )
  collection.for_each_item(fn(item) {
    item.ensure_request().auth().unwrap().clear("bearer")
  })
  let document = @src.collection_to_canonical_json(collection)
  assert_false(document.contains("DUMMY-REMOVED"))
  let reopened = @request.Collection::new(integrity_read(document))
  let found : Array[@variable.VariableList] = []
  reopened.for_each_item(fn(item) {
    match item.request() {
      Some(request) =>
        match request.auth() {
          Some(auth) =>
            match auth.parameters_of("bearer") {
              Some(parameters) => found.push(parameters)
              None => ()
            }
          None => ()
        }
      None => ()
    }
  })
  assert_eq(found.length(), 0)
}

///|
test "variables retain id key and display name combinations" {
  let id_only = @variable.Variable::new(
    Some(integrity_read("{\"id\":\"only-id\",\"value\":\"abc\"}")),
  )
  assert_eq(integrity_text(id_only.to_json(), "id"), Some("only-id"))
  let named = @variable.Variable::new(
    Some(
      integrity_read(
        "{\"id\":\"x\",\"name\":\"Display name\",\"key\":\"x\",\"value\":\"abc\"}",
      ),
    ),
  )
  assert_eq(integrity_text(named.to_json(), "id"), Some("x"))
  assert_eq(integrity_text(named.to_json(), "key"), Some("x"))
  assert_eq(integrity_text(named.to_json(), "name"), Some("Display name"))
}

///|
test "document retains empty collection name raw url body and object path" {
  let collection = @request.Collection::new(
    integrity_read(
      "{\"info\":{\"name\":\"\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[]}",
    ),
  )
  assert_eq(
    integrity_text(
      integrity_field(collection.to_json(), "info").unwrap(),
      "name",
    ),
    Some(""),
  )
  let raw = "https://example.com/users/7?view=full"
  let url = @request.Url::new(Json::object({ "raw": Json::string(raw) }))
  assert_eq(url.to_string(), raw)
  assert_eq(integrity_text(url.to_json(), "raw"), Some(raw))
  let source = integrity_read(
    "{\"host\":[\"example\",\"com\"],\"path\":[\"users\",{\"type\":\"string\",\"value\":\"7\",\"x-flag\":1},\"details\"]}",
  )
  let object_url = @request.Url::new(source)
  assert_eq(
    integrity_field(object_url.to_json(), "path"),
    integrity_field(source, "path"),
  )
  assert_eq(object_url.get_path(), "/users/7/details")
  let body = @request.RequestBody::new(
    integrity_read("{\"raw\":\"PAYLOAD-42\"}"),
  )
  assert_eq(integrity_text(body.to_json(), "raw"), Some("PAYLOAD-42"))
}

///|
test "document export preserves explicit nulls and description extensions" {
  let request = @request.Request::new(
    integrity_read("{\"method\":\"GET\",\"auth\":null,\"body\":null}"),
  )
  let document = request.to_document_json()
  assert_eq(integrity_field(document, "auth"), Some(Json::null()))
  assert_eq(integrity_field(document, "body"), Some(Json::null()))
  let collection = @request.Collection::new(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\",\"description\":{\"content\":\"desc\",\"type\":\"text/plain\",\"x-source\":\"keep\"}},\"item\":[]}",
    ),
  )
  let info = integrity_field(collection.to_document_json(), "info").unwrap()
  assert_eq(
    integrity_text(integrity_field(info, "description").unwrap(), "x-source"),
    Some("keep"),
  )
}

///|
test "document export preserves root underscore fields and stays stable" {
  let source = integrity_read(
    "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\",\"_postman_id\":\"c1\"},\"_rootTag\":\"r\",\"_\":{\"tag\":1},\"x-meta\":[null,\"⭐\"]}",
  )
  let first = @request.Collection::from_document_json(source).to_document_json()
  assert_eq(integrity_text(first, "_rootTag"), Some("r"))
  assert_eq(
    integrity_field(first, "_"),
    Some(Json::object({ "tag": Json::number(1) })),
  )
  assert_eq(integrity_field(first, "x-meta"), integrity_field(source, "x-meta"))
  let second = @request.Collection::from_document_json(first).to_document_json()
  assert_eq(second, first)
}

///|
test "response metadata and null header survive two document exports" {
  let first = @request.Response::new(
    integrity_read(
      "{\"id\":\"r\",\"header\":null,\"body\":\"{}\",\"_postman_previewlanguage\":\"json\"}",
    ),
  ).to_document_json()
  assert_eq(integrity_field(first, "header"), Some(Json::null()))
  assert_eq(integrity_text(first, "_postman_previewlanguage"), Some("json"))
  assert_eq(@request.Response::new(first).to_document_json(), first)
}

///|
test "property list lookup and removal follow current member index" {
  let entry = @property.Property::new(
    Some(integrity_read("{\"id\":\"before\"}")),
  )
  let list = @property.PropertyList::new(populate=[entry])
  entry.set_id(Some("after"))
  assert_true(list.one("after") is Some(_))
  assert_true(list.one("before") is None)
  assert_true(list.has_key("after"))
  assert_false(list.has_key("before"))
  list.remove_key("after")
  assert_eq(list.count(), 0)
}

///|
fn integrity_content_info(value : String) -> @request.ResponseContentInfo {
  let header = Json::object({
    "key": Json::string("content-type"),
    "value": Json::string(value),
  })
  @request.Response::new(Json::object({ "header": Json::array([header]) })).content_info()
}

///|
test "response MIME irregular hal filename and application ogg match upstream" {
  assert_eq(
    integrity_content_info("  application  / hal+ json ").file_name,
    Some("response"),
  )
  let info = integrity_content_info("application/ogg; charset=utf8")
  assert_eq((info.mime_type, info.mime_format), (Some("audio"), Some("ogg")))
}

///|
test "response MIME pdf and html match upstream content info" {
  let pdf = integrity_content_info("application/pdf")
  assert_eq(pdf.mime_type, Some("embed"))
  assert_eq(pdf.mime_format, Some("pdf"))
  assert_eq(pdf.file_extension, Some("pdf"))
  assert_eq(pdf.file_name, Some("response.pdf"))
  assert_eq(pdf.charset, Some("utf8"))
  let html = integrity_content_info("text/html; charset=UTF-8")
  assert_eq(html.mime_type, Some("text"))
  assert_eq(html.mime_format, Some("html"))
  assert_eq(html.file_extension, Some("html"))
  assert_eq(html.file_name, Some("response.html"))
  assert_eq(html.charset, Some("utf8"))
}

///|
test "non-finite numeric conversion emits JSON null instead of a NaN string" {
  let variable = @variable.Variable::new(
    Some(
      integrity_read(
        "{\"key\":\"n\",\"type\":\"number\",\"value\":\"not-a-number\"}",
      ),
    ),
  )
  assert_eq(integrity_field(variable.to_json(), "value"), Some(Json::null()))
}

///|
test "number variable explicit null survives the document chain" {
  let source = integrity_read(
    "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\",\"_postman_id\":\"c1\"},\"item\":[],\"variable\":[{\"key\":\"n\",\"type\":\"number\",\"value\":\"not-a-number\"}]}",
  )
  let first_collection = @request.Collection::from_document_json(source)
  let first = first_collection.to_document_json()
  let first_variable = first_collection.variables().one("n").unwrap()
  assert_eq(first_variable.to_string(), "NaN")
  let second_collection = @request.Collection::from_document_json(first)
  let second_variable = second_collection.variables().one("n").unwrap()
  assert_eq(second_variable.to_string(), "0")
  assert_eq(second_variable.raw(), @variable.Value(Json::null()))
  assert_eq(second_collection.to_document_json(), first)
}

///|
fn expect_document_rejection(
  input : Json,
  expected_path : String,
) -> Unit raise {
  try {
    let _ = @request.Collection::from_document_json(input)
    abort("expected a document rejection at " + expected_path)
  } catch {
    @request.CollectionDocumentError::InvalidDocument(path~, reason~) => {
      assert_eq(path, expected_path)
      assert_true(reason.length() > 0)
    }
  }
}

///|
test "strict collection import rejects invalid structures with paths" {
  expect_document_rejection(Json::array([]), "$")
  expect_document_rejection(integrity_read("{\"item\":[]}"), "$.info")
  expect_document_rejection(
    integrity_read("{\"info\":[],\"item\":[]}"),
    "$.info",
  )
  expect_document_rejection(
    integrity_read("{\"info\":{\"name\":42},\"item\":[]}"),
    "$.info.name",
  )
  expect_document_rejection(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\"},\"item\":[{\"item\":\"wrong\"}]}",
    ),
    "$.item[0].item",
  )
  expect_document_rejection(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":\"wrong\"}",
    ),
    "$.item",
  )
  expect_document_rejection(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[{\"name\":\"broken\"}]}",
    ),
    "$.item[0].request",
  )
  expect_document_rejection(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[{\"id\":\"i\",\"request\":{\"method\":42}}]}",
    ),
    "$.item[0].request.method",
  )
  let valid = @request.Collection::from_document_json(
    integrity_read(
      "{\"info\":{\"name\":\"Audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[{\"id\":\"i\",\"request\":{\"method\":\"GET\",\"url\":\"https://example.com\"}}]}",
    ),
  )
  assert_eq(valid.name(), Some("Audit"))
}

///|
test "nested custom auth imports before clearing active and inactive credentials" {
  let definition = integrity_read(
    "{\"token\":\"DUMMY-CUSTOM-REMOVED\",\"nested\":{\"token\":\"DUMMY-NESTED-REMOVED\",\"levels\":[1,2]}}",
  )
  let nested = integrity_field(definition, "nested").unwrap()
  let extension = integrity_read("{\"nested\":[\"keep\",null]}")
  for selected in ["basic", "custom"] {
    let auth = @request.RequestAuth::new(
      Json::object({
        "type": Json::string(selected),
        "basic": Json::array([]),
        "custom": definition,
        "x-meta": extension,
      }),
    )
    let parameters = auth.parameters_of("custom").unwrap()
    assert_eq(
      parameters.inner().get("token"),
      Some(Json::string("DUMMY-CUSTOM-REMOVED")),
    )
    assert_eq(parameters.inner().get("nested"), Some(nested))
    assert_eq(integrity_field(auth.to_json(), "x-meta"), Some(extension))
    auth.clear("custom")
    let exported = auth.to_json()
    assert_false(exported.stringify().contains("DUMMY-CUSTOM-REMOVED"))
    assert_false(exported.stringify().contains("DUMMY-NESTED-REMOVED"))
    assert_eq(integrity_field(exported, "x-meta"), Some(extension))
    let reread = @request.RequestAuth::new(exported)
    if selected == "custom" {
      assert_eq(integrity_field(exported, "custom"), Some(Json::array([])))
      assert_eq(reread.parameters().unwrap().count(), 0)
    } else {
      assert_eq(integrity_field(exported, "custom"), None)
      assert_true(reread.parameters_of("custom") is None)
      auth.select("custom")
      assert_eq(auth.parameters().unwrap().count(), 0)
    }
  }
}

///|
test "nested inactive custom credentials never return through collection document" {
  let collection = @request.Collection::new(
    integrity_read(
      "{\"info\":{\"name\":\"audit\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"},\"item\":[{\"request\":{\"auth\":{\"type\":\"basic\",\"custom\":{\"token\":\"DUMMY-CUSTOM-REMOVED\",\"nested\":{\"token\":\"DUMMY-NESTED-REMOVED\"}},\"x-meta\":{\"nested\":[\"keep\"]}},\"url\":\"https://example.com\"}}]}",
    ),
  )
  let observed : Array[Json?] = []
  collection.for_each_item(fn(item) {
    let auth = item.ensure_request().auth().unwrap()
    observed.push(
      auth
      .parameters_of("custom")
      .bind(fn(parameters) { parameters.inner().get("token") }),
    )
    auth.clear("custom")
  })
  assert_eq(observed, [Some(Json::string("DUMMY-CUSTOM-REMOVED"))])
  let sdk = collection.to_json().stringify()
  let document = @src.collection_to_canonical_json(collection)
  for exported in [sdk, document] {
    assert_false(exported.contains("DUMMY-CUSTOM-REMOVED"))
    assert_false(exported.contains("DUMMY-NESTED-REMOVED"))
    assert_true(exported.contains("x-meta"))
    let reread = @request.Collection::new(integrity_read(exported))
    let cleared : Array[Bool] = []
    reread.for_each_item(fn(item) {
      cleared.push(
        item.ensure_request().auth().unwrap().parameters_of("custom") is None,
      )
    })
    assert_eq(cleared, [true])
  }
}

///|
test "explicit custom authentication takes precedence over extension shape" {
  let source = integrity_read(
    "{\"type\":\"basic\",\"x-custom\":{\"token\":\"DUMMY-REMOVED\",\"nested\":{\"a\":1}},\"x-meta\":{\"nested\":[\"keep\"]}}",
  )
  let auth = @request.RequestAuth::new(source)
  assert_eq(
    integrity_field(auth.to_json(), "x-custom"),
    integrity_field(source, "x-custom"),
  )
  auth.select("x-custom")
  assert_eq(
    auth.parameters().unwrap().inner().get("token"),
    Some(Json::string("DUMMY-REMOVED")),
  )
  auth.clear("x-custom")
  assert_eq(integrity_field(auth.to_json(), "x-custom"), Some(Json::array([])))
  let untouched = @request.RequestAuth::new(source)
  untouched.clear("x-custom")
  assert_eq(integrity_field(untouched.to_json(), "x-custom"), None)
  untouched.select("x-custom")
  assert_eq(untouched.parameters().unwrap().count(), 0)
  assert_eq(
    integrity_field(untouched.to_json(), "x-meta"),
    integrity_field(source, "x-meta"),
  )
  let selected = @request.RequestAuth::new(
    integrity_read(
      "{\"type\":\"x-custom\",\"x-custom\":{\"token\":\"DUMMY-REMOVED\",\"nested\":{\"a\":1}}}",
    ),
  )
  assert_eq(
    selected.parameters().unwrap().inner().get("token"),
    Some(Json::string("DUMMY-REMOVED")),
  )
  selected.clear("x-custom")
  assert_eq(
    integrity_field(selected.to_json(), "x-custom"),
    Some(Json::array([])),
  )
}
