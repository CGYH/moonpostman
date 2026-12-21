///|
fn extension_fields() -> Map[String, Json] {
  Map([])
  ..set(
    "x-z",
    Json::object({
      "nested": Json::array([
        Json::string("keep"),
        Json::null(),
        Json::boolean(true),
      ]),
    }),
  )
  ..set("x-a", Json::string("first"))
  ..set("emoji", Json::string("😀"))
}

///|
fn with_extensions(fields : Map[String, Json]) -> Json {
  extension_fields().each(fn(key, value) { fields.set(key, value) })
  Json::object(fields)
}

///|
fn assert_extensions(json : Json) -> Unit raise {
  match json {
    Json::Object(fields) => {
      assert_eq(fields.get("x-a"), Some(Json::string("first")))
      assert_eq(fields.get("emoji"), Some(Json::string("😀")))
      assert_true(fields.get("x-z") is Some(Json::Object(_)))
    }
    _ => abort("expected an object with extension fields")
  }
}

///|
fn assert_named_extensions(name : String, json : Json) -> Unit raise {
  match json {
    Json::Object(fields) => {
      assert_eq(
        fields.get("x-a"),
        Some(Json::string("first")),
        msg=name + " x-a",
      )
      assert_eq(
        fields.get("emoji"),
        Some(Json::string("😀")),
        msg=name + " emoji",
      )
      assert_true(fields.get("x-z") is Some(Json::Object(_)), msg=name + " x-z")
    }
    _ => abort(name + " must serialize to an object")
  }
}

///|
fn assert_list_extensions(json : Json) -> Unit raise {
  match json {
    Json::Array([first, ..]) => assert_extensions(first)
    _ => abort("expected a non-empty list with extension fields")
  }
}

///|
test "json roundtrip covers property variable and mutation exports" {
  let property = @property.Property::new(
    Some(with_extensions(Map([])..set("id", Json::string("property-id")))),
  )
  assert_eq(
    property.to_json(),
    @property.Property::new(Some(property.to_json())).to_json(),
  )
  assert_named_extensions("Property", property.to_json())
  assert_named_extensions(
    "Property roundtrip",
    @property.Property::new(Some(property.to_json())).to_json(),
  )
  let base = @property.PropertyBase::new(Some(with_extensions(Map([]))))
  base.retain_extensions(with_extensions(Map([])), [])
  assert_named_extensions("PropertyBase", base.to_json())
  let list = @property.PropertyList::new(populate=[property])
  assert_list_extensions(list.to_json())
  assert_list_extensions(
    @property.PropertyList::new(populate=list.all()).to_json(),
  )
  let mutation = @property.MutationTracker::new(
    Some(with_extensions(Map([])..set("autoCompact", Json::boolean(true)))),
  )
  assert_eq(
    mutation.to_json(),
    @property.MutationTracker::new(Some(mutation.to_json())).to_json(),
  )
  assert_named_extensions("MutationTracker", mutation.to_json())
  assert_named_extensions(
    "MutationTracker roundtrip",
    @property.MutationTracker::new(Some(mutation.to_json())).to_json(),
  )
  let variable = @variable.Variable::new(
    Some(
      with_extensions(
        Map([])
        ..set("key", Json::string("key"))
        ..set("value", Json::string("value")),
      ),
    ),
  )
  assert_eq(
    variable.to_json(),
    @variable.Variable::new(Some(variable.to_json())).to_json(),
  )
  assert_true(
    variable.to_json().stringify().contains("x-a"),
    msg=variable.to_json().stringify(),
  )
  assert_named_extensions("Variable", variable.to_json())
  assert_named_extensions(
    "Variable roundtrip",
    @variable.Variable::new(Some(variable.to_json())).to_json(),
  )
  let variables = @variable.VariableList::new(values=[variable.to_json()])
  assert_list_extensions(variables.to_json())
  assert_list_extensions(
    @variable.VariableList::new(values=[variable.to_json()]).to_json(),
  )
  let scope = @variable.VariableScope::new(
    definition=with_extensions(
      Map([])
      ..set("id", Json::string("scope"))
      ..set("values", variables.to_json()),
    ),
  )
  assert_eq(
    scope.to_json(),
    @variable.VariableScope::new(definition=scope.to_json()).to_json(),
  )
  assert_named_extensions("VariableScope", scope.to_json())
  assert_named_extensions(
    "VariableScope roundtrip",
    @variable.VariableScope::new(definition=scope.to_json()).to_json(),
  )
}

///|
test "json roundtrip covers request primitives auth script and events" {
  let header = @request.Header::new(
    with_extensions(
      Map([])
      ..set("key", Json::string("X-Test"))
      ..set("value", Json::string("value")),
    ),
  )
  assert_extensions(header.to_json())
  assert_list_extensions(
    @request.HeaderList::from_json([header.to_json()]).to_json(),
  )
  assert_extensions(@request.Header::new(header.to_json()).to_json())
  let query = @request.QueryParam::new(
    with_extensions(
      Map([])
      ..set("key", Json::string("query"))
      ..set("value", Json::string("value")),
    ),
  )
  assert_extensions(query.to_json())
  assert_extensions(@request.QueryParam::new(query.to_json()).to_json())
  let form = @request.FormParam::new(
    with_extensions(
      Map([])
      ..set("key", Json::string("form"))
      ..set("value", Json::string("value")),
    ),
  )
  assert_extensions(form.to_json())
  assert_extensions(@request.FormParam::new(form.to_json()).to_json())
  let body = @request.RequestBody::new(
    with_extensions(
      Map([])
      ..set("mode", Json::string("raw"))
      ..set("raw", Json::string("body")),
    ),
  )
  assert_eq(body.to_json(), @request.RequestBody::new(body.to_json()).to_json())
  assert_true(
    body.to_json().stringify().contains("x-z"),
    msg=body.to_json().stringify(),
  )
  assert_named_extensions("RequestBody", body.to_json())
  assert_named_extensions(
    "RequestBody roundtrip",
    @request.RequestBody::new(body.to_json()).to_json(),
  )
  let url = @request.Url::new(
    with_extensions(
      Map([])
      ..set("protocol", Json::string("https"))
      ..set("host", Json::array([Json::string("example"), Json::string("com")]))
      ..set("path", Json::array([Json::string("path")])),
    ),
  )
  assert_named_extensions("Url", url.to_json())
  assert_named_extensions(
    "Url roundtrip",
    @request.Url::new(url.to_json()).to_json(),
  )
  let auth = @request.RequestAuth::new(
    with_extensions(Map([])..set("type", Json::string("basic"))),
  )
  assert_named_extensions("RequestAuth", auth.to_json())
  assert_named_extensions(
    "RequestAuth roundtrip",
    @request.RequestAuth::new(auth.to_json()).to_json(),
  )
  let script = @request.Script::new(
    with_extensions(
      Map([])
      ..set("id", Json::string("script"))
      ..set("exec", Json::string("data only")),
    ),
  )
  assert_named_extensions("Script", script.to_json())
  assert_named_extensions(
    "Script roundtrip",
    @request.Script::new(script.to_json()).to_json(),
  )
  let event = @request.Event::new(
    with_extensions(
      Map([])
      ..set("listen", Json::string("test"))
      ..set("script", script.to_json()),
    ),
  )
  assert_named_extensions("Event", event.to_json())
  assert_list_extensions(
    @request.EventList::new(values=[event.to_json()]).to_json(),
  )
  assert_named_extensions(
    "Event roundtrip",
    @request.Event::new(event.to_json()).to_json(),
  )
}

///|
test "json roundtrip covers content matching response and request exports" {
  let description = @request.Description::new(
    with_extensions(
      Map([])
      ..set("content", Json::string("description"))
      ..set("type", Json::string("text/plain")),
    ),
  )
  assert_extensions(description.to_json())
  assert_extensions(@request.Description::new(description.to_json()).to_json())
  let version = @request.Version::new(
    with_extensions(
      Map([])
      ..set("raw", Json::string("1.2.3"))
      ..set("major", Json::number(1))
      ..set("minor", Json::number(2))
      ..set("patch", Json::number(3))
      ..set("string", Json::string("1.2.3")),
    ),
  )
  assert_extensions(version.to_json())
  assert_extensions(@request.Version::new(version.to_json()).to_json())
  let cookie = @request.Cookie::new(
    with_extensions(
      Map([])
      ..set("name", Json::string("cookie"))
      ..set("value", Json::string("value")),
    ),
  )
  assert_extensions(cookie.to_json())
  assert_list_extensions(
    @request.CookieList::new(values=[cookie.to_json()]).to_json(),
  )
  assert_named_extensions(
    "Cookie roundtrip",
    @request.Cookie::new(cookie.to_json()).to_json(),
  )
  let certificate = @request.Certificate::new(
    with_extensions(Map([])..set("id", Json::string("certificate"))),
  )
  assert_extensions(certificate.to_json())
  assert_list_extensions(
    @request.CertificateList::new(values=[certificate.to_json()]).to_json(),
  )
  assert_named_extensions(
    "Certificate roundtrip",
    @request.Certificate::new(certificate.to_json()).to_json(),
  )
  let proxy = @request.ProxyConfig::new(
    with_extensions(Map([])..set("id", Json::string("proxy"))),
  )
  assert_extensions(proxy.to_json())
  assert_list_extensions(
    @request.ProxyConfigList::new(values=[proxy.to_json()]).to_json(),
  )
  assert_named_extensions(
    "ProxyConfig roundtrip",
    @request.ProxyConfig::new(proxy.to_json()).to_json(),
  )
  let pattern = @request.UrlMatchPattern::new(
    with_extensions(
      Map([])..set("pattern", Json::string("https://example.com/*")),
    ),
  )
  assert_extensions(pattern.to_json())
  assert_list_extensions(
    @request.UrlMatchPatternList::new(values=[pattern.to_json()]).to_json(),
  )
  assert_named_extensions(
    "UrlMatchPattern roundtrip",
    @request.UrlMatchPattern::new(pattern.to_json()).to_json(),
  )
  let request = @request.Request::new(
    with_extensions(
      Map([])..set("url", Json::string("https://example.com/path")),
    ),
  )
  assert_extensions(request.to_json())
  assert_extensions(@request.Request::new(request.to_json()).to_json())
  let response = @request.Response::new(
    with_extensions(
      Map([])
      ..set("id", Json::string("response"))
      ..set("code", Json::number(200)),
    ),
  )
  assert_extensions(response.to_json())
  assert_extensions(@request.Response::new(response.to_json()).to_json())
}

///|
test "json roundtrip covers item group collection and ordered encoding" {
  let item = @request.Item::new(
    with_extensions(
      Map([])
      ..set("id", Json::string("item"))
      ..set("request", Json::string("https://example.com/path")),
    ),
  )
  assert_extensions(item.to_json())
  assert_extensions(@request.Item::new(item.to_json()).to_json())
  let group = @request.ItemGroup::new(
    with_extensions(
      Map([])..set("id", Json::string("group"))..set("item", Json::array([])),
    ),
  )
  assert_extensions(group.to_json())
  assert_extensions(@request.ItemGroup::new(group.to_json()).to_json())
  let collection = @request.Collection::new(
    with_extensions(
      Map([])
      ..set(
        "info",
        Json::object({
          "id": Json::string("collection"),
          "x-info": Json::string("kept"),
        }),
      )
      ..set("item", Json::array([])),
    ),
  )
  assert_extensions(collection.to_json())
  match collection.to_json() {
    Json::Object(fields) =>
      match fields.get("info") {
        Some(Json::Object(info)) =>
          assert_eq(info.get("x-info"), Some(Json::string("kept")))
        _ => abort("collection info must be an object")
      }
    _ => abort("collection must be an object")
  }
  assert_extensions(@request.Collection::new(collection.to_json()).to_json())
  let id_only_collection = @request.Collection::new(
    Json::object({
      "info": Json::object({
        "_postman_id": Json::string("collection-meta"),
        "name": Json::string("Metadata identity"),
      }),
      "item": Json::array([]),
    }),
  )
  assert_eq(id_only_collection.id(), Some("collection-meta"))
  let id_only_json = id_only_collection.to_json()
  match id_only_json {
    Json::Object(fields) => assert_false(fields.contains("_"))
    _ => abort("collection must serialize to an object")
  }
  assert_eq(
    @src.collection_to_canonical_json(id_only_collection),
    @src.collection_to_canonical_json(@request.Collection::new(id_only_json)),
  )
  assert_eq(
    @src.collection_to_canonical_json(collection),
    @src.collection_to_canonical_json(
      @request.Collection::new(collection.to_json()),
    ),
  )
  assert_eq(
    @src.collection_to_canonical_json(collection),
    @src.canonical_json_ordered(collection.to_json(), [
      "info", "item", "event", "auth", "variable",
    ]),
  )
  assert_eq(
    @src.parse_json(@src.canonical_json(collection.to_json())),
    collection.to_json(),
  )
  let ordered = Json::object({
    "unknown": Json::string("last"),
    "name": Json::string("first"),
    "id": Json::string("zero"),
  })
  assert_eq(
    @src.canonical_json_ordered(ordered, ["id", "name"]),
    "{\"id\":\"zero\",\"name\":\"first\",\"unknown\":\"last\"}",
  )
  assert_eq(
    @src.canonical_json(ordered),
    "{\"id\":\"zero\",\"name\":\"first\",\"unknown\":\"last\"}",
  )
  let duplicate = @json.parse(
    "{\"key\":\"first\",\"key\":\"last\",\"nested\":{\"x\":null,\"x\":\"kept\"}}",
  )
  assert_eq(
    duplicate,
    Json::object({
      "key": Json::string("last"),
      "nested": Json::object({ "x": Json::string("kept") }),
    }),
  )
}
