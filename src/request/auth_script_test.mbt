///|
fn auth_definition() -> Json {
  Json::object({
    "noauth": Json::object({ "foo": Json::string("bar") }),
    "basic": Json::object({
      "username": Json::string("u"),
      "password": Json::string("p"),
    }),
    "type": Json::string("noauth"),
  })
}

///|
fn json_field(value : Json, key : String) -> Json? {
  match value {
    Json::Object(fields) => fields.get(key)
    _ => None
  }
}

///|
test "request auth switches between multiple types" {
  let auth = @request.RequestAuth::new(auth_definition())
  assert_eq(auth.selected_type(), Some("noauth"))
  assert_eq(
    auth.parameters().unwrap().inner().get("foo"),
    Some(Json::string("bar")),
  )
  auth.select("basic")
  assert_eq(auth.selected_type(), Some("basic"))
  assert_eq(
    auth.parameters().unwrap().inner().get("username"),
    Some(Json::string("u")),
  )
  assert_eq(
    auth.parameters().unwrap().inner().get("password"),
    Some(Json::string("p")),
  )
  assert_eq(auth.parameters_of("noauth").unwrap().count(), 1)
  let empty = @request.RequestAuth::new(
    Json::object({ "type": Json::string("noauth") }),
  )
  empty.select("basic")
  assert_eq(empty.parameters().unwrap().count(), 0)
}

///|
test "request auth updates incrementally and empty arrays preserve values" {
  let auth = @request.RequestAuth::new(auth_definition())
  auth.update(Json::object({ "foo1": Json::string("bar1") }), type_="noauth")
  assert_eq(
    auth.parameters().unwrap().inner().get("foo"),
    Some(Json::string("bar")),
  )
  assert_eq(
    auth.parameters().unwrap().inner().get("foo1"),
    Some(Json::string("bar1")),
  )
  auth.update(Json::object({ "foo2": Json::string("bar2") }))
  assert_eq(
    auth.parameters().unwrap().inner().get("foo2"),
    Some(Json::string("bar2")),
  )
  auth.update(Json::object({ "fooNull": Json::string("fallback") }), type_="")
  assert_eq(
    auth.parameters().unwrap().inner().get("fooNull"),
    Some(Json::string("fallback")),
  )
  auth.select(
    "noauth",
    definition=Json::object({ "foo3": Json::string("bar3") }),
  )
  assert_eq(
    auth.parameters().unwrap().inner().get("foo3"),
    Some(Json::string("bar3")),
  )
  auth.select("noauth", definition=Json::array([]))
  assert_eq(
    auth.parameters().unwrap().inner().get("foo"),
    Some(Json::string("bar")),
  )
  assert_eq(auth.parameters().unwrap().count(), 5)
}

///|
test "request auth constructor loads custom slots and clear stays cleared" {
  let auth = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("basic"),
      "basic": Json::array([
        Json::object({
          "key": Json::string("username"),
          "value": Json::string("user"),
        }),
      ]),
      "custom": Json::array([
        Json::object({ "key": Json::string("x"), "value": Json::string("abc") }),
      ]),
      "x-meta": Json::object({
        "nested": Json::array([Json::string("keep"), Json::null()]),
      }),
    }),
  )
  assert_eq(auth.selected_type(), Some("basic"))
  assert_eq(
    auth.parameters_of("custom").unwrap().inner().get("x"),
    Some(Json::string("abc")),
  )
  auth.select("custom")
  assert_eq(
    auth.parameters().unwrap().inner().get("x"),
    Some(Json::string("abc")),
  )
  auth.clear("custom")
  assert_eq(auth.parameters().unwrap().count(), 0)
  assert_eq(
    @property.json_object_get(auth.to_json(), "custom"),
    Some(Json::array([])),
  )
  auth.select("basic")
  auth.clear("basic")
  assert_true(auth.parameters_of("basic") is Some(_))
  let uncleared = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("basic"),
      "custom": Json::array([
        Json::object({ "key": Json::string("x"), "value": Json::string("abc") }),
      ]),
      "basic": Json::array([]),
    }),
  )
  uncleared.clear("custom")
  assert_true(uncleared.parameters_of("custom") is None)
  let json = uncleared.to_json()
  assert_false(@property.json_object_has(json, "custom"))
  uncleared.select("custom")
  assert_eq(uncleared.parameters().unwrap().count(), 0)
  let reread = @request.RequestAuth::new(json)
  assert_true(reread.parameters_of("custom") is None)
  assert_true(@property.json_object_has(auth.to_json(), "x-meta"))
  let object_custom = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("basic"),
      "custom": Json::object({ "x": Json::string("abc") }),
    }),
  )
  assert_eq(
    object_custom.parameters_of("custom").unwrap().inner().get("x"),
    Some(Json::string("abc")),
  )
}

///|
test "request auth assimilates array definitions and preserves metadata" {
  let auth = @request.RequestAuth::new(
    Json::object({ "type": Json::string("basic") }),
  )
  auth.update(
    Json::array([
      Json::object({
        "key": Json::string("username"),
        "value": Json::string("first"),
        "type": Json::string("string"),
      }),
      Json::object({
        "key": Json::string("username"),
        "value": Json::string("last"),
        "disabled": Json::boolean(true),
      }),
    ]),
  )
  assert_eq(auth.parameters().unwrap().count(), 1)
  assert_eq(
    auth.parameters().unwrap().inner().get("username"),
    Some(Json::string("last")),
  )
  assert_eq(
    auth.parameters().unwrap().to_object().get("username"),
    Some(Json::string("last")),
  )
  match auth.to_json() {
    Json::Object(fields) =>
      match fields.get("basic") {
        Some(Json::Array(items)) => assert_eq(items.length(), 1)
        _ => abort("basic parameters must be an array")
      }
    _ => abort("auth JSON must be an object")
  }
}

///|
test "request auth invalid input is ignored" {
  let auth = @request.RequestAuth::new(auth_definition())
  auth.update(Json::object({ "other": Json::string("ignored") }), type_="type")
  assert_true(auth.parameters_of("type") is None)
  for invalid in [Json::null(), Json::string("options"), Json::boolean(true)] {
    auth.update(invalid)
    assert_eq(
      auth.parameters().unwrap().inner().get("foo"),
      Some(Json::string("bar")),
    )
  }
  auth.update(Json::object({}))
  assert_eq(auth.parameters().unwrap().count(), 1)
  auth.select("type")
  assert_eq(auth.selected_type(), Some("noauth"))
  assert_true(@request.RequestAuth::is_valid_type("custom-auth"))
  assert_false(@request.RequestAuth::is_valid_type("type"))
}

///|
test "request auth clear current keeps empty list and clear other removes it" {
  let auth = @request.RequestAuth::new(auth_definition())
  auth.clear("basic")
  assert_true(auth.parameters_of("basic") is None)
  auth.clear("noauth")
  assert_eq(auth.parameters().unwrap().count(), 0)
  assert_eq(auth.selected_type(), Some("noauth"))
  auth.clear("missing")
  assert_eq(auth.parameters().unwrap().count(), 0)
}

///|
test "request auth parent chain and json round trip" {
  let parent = @property.Property::empty()
  let auth = @request.RequestAuth::new(auth_definition(), parent~)
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(auth.parameters().unwrap()).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(auth),
  )
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(auth).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(parent),
  )
  let round_trip = @request.RequestAuth::new(auth.to_json())
  assert_eq(round_trip.to_json(), auth.to_json())
}

///|
test "standard auth types cover v2.1 while custom names remain valid" {
  let expected = [
    "noauth", "basic", "bearer", "digest", "oauth1", "oauth2", "hawk", "awsv4", "ntlm",
    "apikey", "edgegrid",
  ]
  for name in expected {
    assert_eq(@request.StandardAuthType::parse(name).unwrap().name(), name)
  }
  assert_true(@request.StandardAuthType::parse("unknown") is None)
  let auth = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("custom"),
      "custom": Json::object({ "value": Json::string("kept") }),
    }),
  )
  assert_true(auth.standard_type() is None)
  assert_eq(
    auth.parameters().unwrap().inner().get("value"),
    Some(Json::string("kept")),
  )
  let array_auth = @request.RequestAuth::new(
    Json::object({
      "type": Json::string("custom"),
      "custom": Json::array([
        Json::object({
          "key": Json::string("value"),
          "value": Json::string("array"),
        }),
      ]),
    }),
  )
  assert_eq(
    @request.RequestAuth::new(array_auth.to_json())
    .parameters()
    .unwrap()
    .inner()
    .get("value"),
    Some(Json::string("array")),
  )
}

///|
test "script constructs source lines ids and default type" {
  let script = @request.Script::from_source("first\r\nsecond\nthird")
  assert_eq(script.exec(), Some(["first", "second", "third"]))
  assert_eq(script.to_source(), Some("first\nsecond\nthird"))
  assert_eq(script.script_type(), Some("text/javascript"))
  assert_true(script.id() is Some(_))
  assert_false(script.is_empty())
  let lines = @request.Script::from_lines(["one", "two"])
  assert_eq(lines.to_source(), Some("one\ntwo"))
  let explicit = @request.Script::new(
    Json::object({ "id": Json::string("ID1") }),
  )
  assert_eq(explicit.id(), Some("ID1"))
  assert_true(explicit.is_empty())
}

///|
test "script src takes precedence and updates preserve id" {
  let script = @request.Script::from_source("old script")
  let id = script.id()
  script.update(Json::string("new script"))
  assert_eq(script.id(), id)
  script.update(
    Json::object({
      "src": Json::string(
        "https://cdnjs.cloudflare.com/ajax/libs/jquery/3.2.1/jquery.min.js",
      ),
    }),
  )
  assert_eq(script.id(), id)
  assert_eq(script.exec(), Some(["new script"]))
  assert_eq(script.src().unwrap().protocol(), Some("https"))
  assert_false(script.is_empty())
  script.update(Json::object({ "exec": Json::string("ignored while src") }))
  assert_eq(
    script.exec(),
    Some(["new script"]),
    msg="src blocks later exec updates",
  )
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(script.src().unwrap()).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(script),
  )
  let both = @request.Script::new(
    Json::object({
      "src": Json::string("https://cdn.example/x.js"),
      "exec": Json::string("should not stay"),
    }),
  )
  assert_true(both.exec() is None)
  let reverse = @request.Script::new(
    Json::object({ "src": Json::string("https://cdn.example/x.js") }),
  )
  reverse.update(Json::object({ "exec": Json::string("late") }))
  assert_true(reverse.exec() is None, msg="src blocks exec on reverse update")
  let invalid = @request.Script::new(
    Json::object({ "exec": Json::number(123) }),
  )
  assert_true(invalid.exec() is None)
  invalid.update(Json::null())
  assert_true(invalid.exec() is None)
}

///|
test "script serializes packages requests and preserves exec content" {
  let definition = Json::object({
    "id": Json::string("script-id"),
    "type": Json::string("text/javascript"),
    "exec": Json::array([
      Json::string("console.log(\"not executed\");"),
      Json::string("// data only"),
    ]),
    "packages": Json::object({
      "lodash": Json::object({ "id": Json::string("lodash-id") }),
    }),
    "requests": Json::object({
      "request-id": Json::object({
        "location": Json::array([Json::string("folder")]),
        "workspace": Json::string("workspace"),
        "collection": Json::string("collection"),
      }),
    }),
  })
  let script = @request.Script::new(definition)
  assert_eq(script.to_json(), definition)
  assert_eq(script.packages(), json_field(definition, "packages"))
  assert_eq(script.requests(), json_field(definition, "requests"))
}

///|
test "script empty cases and malformed source" {
  assert_true(@request.Script::new(Json::object({})).is_empty())
  assert_true(@request.Script::from_source("").is_empty())
  assert_true(@request.Script::from_lines(["", "  ", "\t"]).is_empty())
  assert_false(@request.Script::from_source("let answer = 42;").is_empty())
  assert_eq(
    @request.Script::new(
      Json::object({ "type": Json::string("text/javascript") }),
    ).to_source(),
    None,
  )
}

///|
test "event constructs with listen case and script data" {
  let event = @request.Event::new(
    Json::object({
      "id": Json::string("event-id"),
      "listen": Json::string("preRequest"),
      "script": Json::object({
        "type": Json::string("text/javascript"),
        "exec": Json::string("console.log(\"hello\");"),
        "packages": Json::object({}),
      }),
    }),
  )
  assert_eq(event.id(), Some("event-id"))
  assert_eq(event.listen(), Some("preRequest"))
  assert_eq(event.script().unwrap().exec(), Some(["console.log(\"hello\");"]))
  assert_eq(event.script().unwrap().packages(), Some(Json::object({})))
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(event.script().unwrap()).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(event),
  )
}

///|
test "event updates with strings arrays objects and existing script" {
  let event = @request.Event::new(
    Json::object({ "listen": Json::string("test") }),
  )
  event.update(Json::object({ "script": Json::string("first") }))
  assert_eq(event.script().unwrap().exec(), Some(["first"]))
  event.update(
    Json::object({ "script": Json::array([Json::string("second")]) }),
  )
  assert_eq(event.script().unwrap().exec(), Some(["second"]))
  event.update(
    Json::object({
      "script": Json::object({
        "id": Json::string("replacement"),
        "exec": Json::string("third"),
      }),
    }),
  )
  assert_eq(event.script().unwrap().id(), Some("replacement"))
  assert_eq(event.script().unwrap().exec(), Some(["third"]))
  event.set_script(@request.Script::from_source("existing"))
  assert_eq(event.script().unwrap().exec(), Some(["existing"]))
}

///|
test "event empty update retains state and replacement drops old exec" {
  let event = @request.Event::new(
    Json::object({
      "id": Json::string("my-global-script-1"),
      "listen": Json::string("test"),
      "script": Json::object({
        "type": Json::string("text/javascript"),
        "exec": Json::string("console.log(\"hello\");"),
        "packages": Json::object({}),
      }),
    }),
  )
  event.update(Json::object({}))
  assert_eq(event.script().unwrap().exec(), Some(["console.log(\"hello\");"]))
  event.update(
    Json::object({
      "script": Json::object({ "id": Json::string("my-new-script") }),
    }),
  )
  assert_eq(event.script().unwrap().id(), Some("my-new-script"))
  assert_true(event.script().unwrap().exec() is None)
  assert_true(event.script().unwrap().packages() is None)
  assert_true(event.script().unwrap().requests() is None)
}

///|
test "event json round trip keeps optional metadata absent" {
  let event = @request.Event::new(
    Json::object({
      "id": Json::string("event-id"),
      "listen": Json::string("test"),
      "script": Json::object({ "exec": Json::string("updated") }),
    }),
  )
  let json = event.to_json()
  match json {
    Json::Object(fields) => {
      let script = fields.get("script").unwrap()
      match script {
        Json::Object(script_fields) => {
          assert_false(script_fields.contains("packages"))
          assert_false(script_fields.contains("requests"))
        }
        _ => abort("script must be an object")
      }
    }
    _ => abort("event must be an object")
  }
  let parsed = @request.Event::new(json)
  assert_eq(parsed.to_json(), json)
}

///|
test "property id setter keeps explicit and generated identity" {
  let property = @property.Property::empty()
  property.set_id(Some("assigned"))
  assert_eq(property.id(), Some("assigned"))
  property.set_id(None)
  assert_eq(property.id(), None)
}

///|
test "request auth variable list merge and type validation" {
  let source = @variable.VariableList::new(values=[
    Json::object({ "key": Json::string("token"), "value": Json::string("abc") }),
  ])
  let auth = @request.RequestAuth::new(
    Json::object({ "type": Json::string("basic") }),
  )
  auth.update_variables(source, type_="custom")
  assert_eq(
    auth.parameters_of("custom").unwrap().inner().get("token"),
    Some(Json::string("abc")),
  )
  auth.use_variables("custom", source)
  assert_eq(auth.selected_type(), Some("custom"))
  assert_eq(
    auth.parameters().unwrap().inner().get("token"),
    Some(Json::string("abc")),
  )
  assert_true(@request.RequestAuth::is_valid_type(""))
  assert_true(@request.RequestAuth::is_valid_type("custom-auth"))
  assert_false(@request.RequestAuth::is_valid_type("type"))
  auth.select("type")
  auth.update(Json::object({ "x": Json::string("no") }), type_="type")
  assert_true(auth.parameters_of("type") is None)
  assert_eq(auth.meta(keys=["missing"]).length(), 0)
  auth.describe("auth docs")
  assert_true(
    @property.json_object_get(auth.to_json(), "description") is Some(_),
  )
}

///|
test "all standard auth types construct switch update and clear" {
  let names = [
    "noauth", "basic", "bearer", "digest", "oauth1", "oauth2", "hawk", "awsv4", "ntlm",
    "apikey", "edgegrid",
  ]
  for name in names {
    let definition : Map[String, Json] = Map([("type", Json::string(name))])
    definition.set(name, Json::object({ "token": Json::string("v") }))
    let auth = @request.RequestAuth::new(Json::object(definition))
    assert_eq(auth.selected_type(), Some(name))
    assert_eq(
      auth.parameters_of(name).unwrap().inner().get("token"),
      Some(Json::string("v")),
    )
    auth.clear(name)
    assert_eq(auth.parameters_of(name).unwrap().count(), 0)
    auth.update(Json::object({ "token": Json::string("u") }), type_=name)
    assert_eq(
      auth.parameters_of(name).unwrap().inner().get("token"),
      Some(Json::string("u")),
    )
    auth.select("basic")
    assert_eq(auth.selected_type(), Some("basic"))
    auth.clear(name)
    if name != "basic" {
      assert_true(auth.parameters_of(name) is None)
      assert_false(@property.json_object_has(auth.to_json(), name))
    } else {
      assert_eq(auth.parameters_of("basic").unwrap().count(), 0)
      assert_true(@property.json_object_has(auth.to_json(), "basic"))
    }
  }
}
