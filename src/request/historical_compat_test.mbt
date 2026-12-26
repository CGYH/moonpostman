///|
// Historical behavior is opt-in; fixed SDK behavior remains the default.
test "historical compatibility options retain the six released behaviors" {
  let body = @request.RequestBody::new(
    Json::object({
      "mode": Json::string("urlencoded"),
      "urlencoded": Json::string(""),
    }),
  )
  assert_true(body.urlencoded(legacy_empty_absent=true) is None)
  assert_eq(body.urlencoded().unwrap().count(), 0)
  let headers = "X-Long: first\r\n second\r\n\tthird\r\n: no-key\r\nBad Key: value\r\nNoColon\r\nX-Empty:   \r\n"
  assert_eq(
    @property.json_object_get(
      @request.Header::parse(headers, legacy_unfold=true)[0],
      "value",
    ),
    Some(Json::string("first second\tthird")),
  )
  assert_eq(
    @property.json_object_get(@request.Header::parse(headers)[0], "value"),
    Some(Json::string("first")),
  )
  let cert = @request.Certificate::new(
    Json::object({ "cert": Json::object({ "value": Json::string("private") }) }),
  )
  let old = cert.to_legacy_json()
  assert_true(@property.json_object_get(old, "id") is Some(_))
  assert_eq(@property.json_object_get(old, "key"), None)
  assert_eq(@property.json_object_get(old, "pfx"), None)
  assert_eq(@property.json_object_get(old, "cert"), Some(Json::object({})))
  assert_eq(
    @property.json_object_get(cert.to_json(), "key"),
    Some(Json::object({})),
  )
  let script = @request.Script::from_source("old script")
  script.update(Json::string("new script"))
  script.update(
    Json::object({ "src": Json::string("https://example.test/script.js") }),
  )
  assert_true(script.exec(legacy_src_wins=true) is None)
  assert_true(script.is_empty(legacy_src_wins=true))
  assert_eq(script.exec(), Some(["new script"]))
  assert_false(script.is_empty())
  let vars = @variable.VariableList::new()
  assert_eq(
    vars.replace("{{$randomInt}}/{{$guid}}", preserve_dynamic=true),
    "{{$randomInt}}/{{$guid}}",
  )
  let vars = @variable.VariableList::from_variables([
    @variable.Variable::from_parts("somevar", Json::string("value")),
  ])
  assert_eq(
    vars.replace("{{$guid}} {{$timestamp}} {{somevar}}", preserve_dynamic=true),
    "{{$guid}} {{$timestamp}} value",
  )
}
