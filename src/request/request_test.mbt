///|
test "request constructs string url method and full properties" {
  let simple = @request.Request::new(
    Json::string("https://postman-echo.com/get"),
  )
  assert_eq(simple.http_method(), "GET")
  assert_eq(simple.url().protocol(), Some("https"))
  assert_eq(simple.headers().count(), 0)
  assert_true(simple.auth() is None)
  let request = @request.Request::new(
    Json::object({
      "method": Json::string("post"),
      "url": Json::object({
        "host": Json::array([Json::string("postman-echo"), Json::string("com")]),
        "protocol": Json::string("http"),
        "query": Json::array([]),
        "variable": Json::array([]),
      }),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("application/json"),
        }),
      ]),
      "body": Json::object({
        "mode": Json::string("raw"),
        "raw": Json::string("POSTMAN"),
      }),
      "auth": Json::object({
        "type": Json::string("basic"),
        "basic": Json::array([
          Json::object({
            "key": Json::string("username"),
            "value": Json::string("postman"),
          }),
        ]),
      }),
      "proxy": Json::object({ "host": Json::string("proxy.com") }),
      "certificate": Json::object({}),
    }),
  )
  assert_eq(request.http_method(), "POST")
  assert_eq(request.headers().count(), 1)
  assert_eq(request.body().unwrap().to_string(), "POSTMAN")
  assert_eq(request.auth().unwrap().selected_type(), Some("basic"))
  assert_eq(request.proxy().unwrap().host(), "proxy.com")
  assert_true(request.certificate() is Some(_))
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(request.auth().unwrap()).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(request),
  )
  let null_auth = @request.Request::new(Json::object({ "auth": Json::null() }))
  assert_true(null_auth.auth() is None)
  match null_auth.to_json() {
    Json::Object(fields) => assert_false(fields.contains("auth"))
    _ => abort("request must serialize to object")
  }
}

///|
test "request updates url headers method and optional properties" {
  let request = @request.Request::new(Json::object({}))
  request.update(
    Json::object({
      "method": Json::number(12345),
      "url": Json::string("https://postman-echo.com/:path"),
      "header": Json::array([
        Json::object({ "key": Json::string("A"), "value": Json::string("one") }),
      ]),
      "body": Json::object({
        "mode": Json::string("raw"),
        "raw": Json::string("first"),
      }),
    }),
  )
  assert_eq(request.http_method(), "12345")
  assert_eq(request.headers().count(), 1)
  request.update(
    Json::object({
      "method": Json::boolean(false),
      "header": Json::array([
        Json::object({ "key": Json::string("B"), "value": Json::string("two") }),
      ]),
      "body": Json::object({
        "mode": Json::string("raw"),
        "raw": Json::string("second"),
      }),
    }),
  )
  assert_eq(request.http_method(), "FALSE")
  assert_eq(request.headers().count(), 1)
  assert_eq(request.headers().all()[0].key(), "B")
  assert_eq(request.body().unwrap().to_string(), "second")
  request.update(Json::object({ "method": Json::null() }))
  assert_eq(request.http_method(), "GET")
  let retained = @request.Request::new(
    Json::object({
      "proxy": Json::object({ "host": Json::string("proxy.com") }),
      "certificate": Json::object({}),
    }),
  )
  retained.update(Json::object({ "method": Json::string("POST") }))
  assert_true(retained.proxy() is Some(_))
  assert_true(retained.certificate() is Some(_))
}

///|
test "request header get add upsert remove and traversal" {
  let request = @request.Request::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("name"),
          "value": Json::string("alpha"),
        }),
        Json::object({
          "key": Json::string("name"),
          "value": Json::string("beta"),
        }),
        Json::object({
          "key": Json::string("Name"),
          "value": Json::string("alpha, beta"),
        }),
        Json::object({
          "key": Json::string("name"),
          "value": Json::string("gamma"),
          "disabled": Json::boolean(true),
        }),
      ]),
    }),
  )
  let headers = request.get_headers()
  assert_eq(
    headers.get("name"),
    Some(
      Json::array([
        Json::string("alpha"),
        Json::string("beta"),
        Json::string("gamma"),
      ]),
    ),
  )
  assert_eq(headers.get("Name"), Some(Json::string("alpha, beta")))
  let enabled = request.get_headers(enabled=true, ignore_case=true)
  assert_eq(
    enabled.get("name"),
    Some(
      Json::array([
        Json::string("alpha"),
        Json::string("beta"),
        Json::string("alpha, beta"),
      ]),
    ),
  )
  request.add_header(
    Json::object({
      "key": Json::string("third"),
      "value": Json::string("header"),
    }),
  )
  request.upsert_header(
    Json::object({
      "key": Json::string("third"),
      "value": Json::string("changed"),
    }),
  )
  assert_eq(
    request.headers().one("third").unwrap().value(),
    Some(Json::string("changed")),
  )
  let visited : Array[String] = []
  request.for_each_header(fn(header) { visited.push(header.key()) })
  assert_eq(visited.length(), 5)
  request.remove_header("THIRD", ignore_case=true)
  assert_true(request.headers().one("third") is None)
  request.remove_header("name")
  assert_eq(request.headers().count(), 1)
  request.upsert_header(
    Json::object({ "key": Json::string(""), "value": Json::string("ignored") }),
  )
  assert_eq(request.headers().count(), 1)
  request.add_header(Json::null())
  assert_eq(request.headers().count(), 1)
}

///|
test "request query params auth and cloning" {
  let request = @request.Request::new(Json::string("postman-echo.com/get"))
  request.add_query_params("hello=what%20up&omg=thisisawesome")
  assert_eq(request.url().query().count(), 2)
  request.remove_query_params(["hello"])
  assert_eq(request.url().query().count(), 1)
  assert_eq(request.url().query().all()[0].key(), Some(Json::string("omg")))
  request.authorize_using(
    Some("noauth"),
    definition=Json::object({ "foo": Json::string("bar") }),
  )
  request.authorize_using(
    Some("basic"),
    definition=Json::object({
      "username": Json::string("foo"),
      "password": Json::string("bar"),
    }),
  )
  assert_eq(request.auth().unwrap().selected_type(), Some("basic"))
  assert_eq(request.auth().unwrap().parameters_of("noauth").unwrap().count(), 1)
  request.authorize_using(Some("type"))
  assert_eq(request.auth().unwrap().selected_type(), Some("basic"))
  request.authorize_using(Some("basic"))
  assert_eq(request.auth().unwrap().parameters_of("basic").unwrap().count(), 0)
  request.authorize_definition(
    Json::object({
      "type": Json::string("basic"),
      "username": Json::string("foo"),
      "password": Json::string("bar"),
    }),
  )
  assert_eq(request.auth().unwrap().parameters_of("basic").unwrap().count(), 2)
  let array_method = @request.Request::new(
    Json::object({
      "method": Json::array([Json::number(1), Json::number(2), Json::number(3)]),
    }),
  )
  assert_eq(array_method.http_method(), "1,2,3")
  let object_method = @request.Request::new(
    Json::object({ "method": Json::object({ "name": Json::string("GET") }) }),
  )
  assert_eq(object_method.http_method(), "[OBJECT OBJECT]")
  let cloned = request.clone()
  assert_eq(cloned.to_json(), request.to_json())
  request.authorize_using(None)
  assert_true(request.auth() is None)
}

///|
test "request size computed content length and json round trip" {
  let empty = @request.Request::new(Json::object({}))
  assert_eq(empty.size().body, 0)
  assert_eq(empty.size().header, 18)
  assert_eq(empty.size().total, 18)
  assert_eq(empty.size().source, "COMPUTED")
  let raw = @request.Request::new(
    Json::object({
      "body": Json::object({
        "mode": Json::string("raw"),
        "raw": Json::string("POSTMAN"),
      }),
    }),
  )
  assert_eq(raw.size().body, 7)
  assert_eq(raw.size().total, 25)
  let encoded = @request.Request::new(
    Json::object({
      "body": Json::object({
        "mode": Json::string("urlencoded"),
        "urlencoded": Json::array([
          Json::object({
            "key": Json::string("foo"),
            "value": Json::string("bar"),
          }),
        ]),
      }),
    }),
  )
  assert_eq(encoded.size().body, 7)
  let connection = @request.Request::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Connection"),
          "value": Json::string("foo"),
        }),
      ]),
    }),
  )
  assert_eq(connection.size().header, 35)
  let declared = @request.Request::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Length"),
          "value": Json::number(7),
        }),
      ]),
      "body": Json::object({
        "mode": Json::string("raw"),
        "raw": Json::string("POSTMAN"),
      }),
    }),
  )
  assert_eq(declared.size().body, 7)
  assert_eq(declared.size().header, 37)
  assert_eq(declared.size().total, 44)
  assert_eq(declared.size().source, "CONTENT-LENGTH")
  let reconstructed = @request.Request::new(declared.to_json())
  assert_eq(reconstructed.to_json(), declared.to_json())
}

///|
test "response original request is a real request with parent chain" {
  let response = @request.Response::new(
    Json::object({
      "code": Json::number(200),
      "originalRequest": Json::object({
        "url": Json::string("https://postman-echo.com/get"),
        "method": Json::string("POST"),
      }),
    }),
  )
  let original = response.original_request().unwrap()
  assert_eq(original.http_method(), "POST")
  assert_eq(original.url().to_string(), "https://postman-echo.com/get")
  assert_eq(
    @property.PropertyOwner::owner_uid(
      @property.PropertyOwner::owner_raw_parent(original).unwrap(),
    ),
    @property.PropertyOwner::owner_uid(response),
  )
  match response.to_json() {
    Json::Object(fields) =>
      match fields.get("originalRequest") {
        Some(Json::Object(request)) => {
          assert_eq(request.get("method"), Some(Json::string("POST")))
          assert_true(request.get("url") is Some(_))
        }
        _ => abort("originalRequest must serialize as an object")
      }
    _ => abort("response must serialize as an object")
  }
}
