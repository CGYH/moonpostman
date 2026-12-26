///|
fn assert_url_parts(
  url : @request.Url,
  protocol : String?,
  host : Array[String]?,
  port : Json?,
  path : Array[String]?,
) -> Unit raise {
  assert_eq(url.protocol(), protocol)
  assert_eq(url.host(), host)
  assert_eq(url.port(), port)
  assert_eq(url.path(), path)
}

///|
test "url parses full components and path variables" {
  let url = @request.Url::from_text(
    "https://user:pass@postman-echo.com/:path/get?a=1&b=2#heading",
  )
  assert_url_parts(
    url,
    Some("https"),
    Some(["postman-echo", "com"]),
    None,
    Some([":path", "get"]),
  )
  assert_eq(url.hash(), Some("heading"))
  assert_eq(url.auth().unwrap().user, Some("user"))
  assert_eq(url.auth().unwrap().password, Some("pass"))
  assert_eq(url.query().count(), 2)
  assert_eq(url.variables().count(), 1)
  assert_eq(url.variables().all()[0].key_string(), Some("path"))
  assert_eq(url.get_path(unresolved=true), "/:path/get")
  assert_eq(url.get_path(), "/:path/get")
}

///|
test "url parses host query values without stealing protocol auth" {
  let no_protocol = @request.Url::from_text("google.com?param=https://fb.com")
  assert_eq(no_protocol.host(), Some(["google", "com"]))
  assert_eq(no_protocol.query().count(), 1)
  assert_eq(
    no_protocol.query().all()[0].value(),
    Some(Json::string("https://fb.com")),
  )
  let protocol = @request.Url::from_text(
    "http://google.com?param=https://fb.com",
  )
  assert_eq(protocol.protocol(), Some("http"))
  assert_eq(
    protocol.query().all()[0].value(),
    Some(Json::string("https://fb.com")),
  )
  let email = @request.Url::from_text(
    "localhost:80/api/validate-email?user_email=fred@gmail.com",
  )
  assert_eq(email.port(), Some(Json::string("80")))
  assert_eq(email.path(), Some(["api", "validate-email"]))
  assert_eq(
    email.query().all()[0].value(),
    Some(Json::string("fred@gmail.com")),
  )
}

///|
test "url parses ipv4 protocol port paths and trailing separators" {
  assert_url_parts(
    @request.Url::from_text("127.0.0.1"),
    None,
    Some(["127", "0", "0", "1"]),
    None,
    None,
  )
  assert_url_parts(
    @request.Url::from_text("http://127.0.0.1:80"),
    Some("http"),
    Some(["127", "0", "0", "1"]),
    Some(Json::string("80")),
    None,
  )
  assert_url_parts(
    @request.Url::from_text("http://127.0.0.1:8080/hello/world/"),
    Some("http"),
    Some(["127", "0", "0", "1"]),
    Some(Json::string("8080")),
    Some(["hello", "world", ""]),
  )
  let with_query = @request.Url::from_text(
    "127.0.0.1/hello/world/?query=param#?test-api=true",
  )
  assert_eq(with_query.path(), Some(["hello", "world", ""]))
  assert_eq(with_query.hash(), Some("?test-api=true"))
  assert_eq(with_query.get_query_string(), "query=param")
}

///|
test "url parses variable protocol host and port with reserved characters" {
  let reserved = "{{p://}}://{{@}}:{{###}}@{{host.name}}:{{:p}}/{{f/o/o}}/bar?{{?}}={{&}}#{{[#]}}"
  let url = @request.Url::from_text(reserved)
  assert_eq(url.protocol(), Some("{{p://}}"))
  assert_eq(url.host(), Some(["{{host.name}}"]))
  assert_eq(url.port(), Some(Json::string("{{:p}}")))
  assert_eq(url.path(), Some(["{{f/o/o}}", "bar"]))
  assert_eq(url.auth().unwrap().user, Some("{{@}}"))
  assert_eq(url.auth().unwrap().password, Some("{{###}}"))
  assert_eq(url.hash(), Some("{{[#]}}"))
  assert_eq(url.query().count(), 1)
  assert_eq(url.query().all()[0].key(), Some(Json::string("{{?}}")))
  assert_eq(url.query().all()[0].value(), Some(Json::string("{{&}}")))
  assert_eq(url.to_string(), reserved)
  let mixed = @request.Url::from_text("127.0.1{{ip.subnet}}2.1/get")
  assert_eq(mixed.host(), Some(["127", "0", "1{{ip.subnet}}2", "1"]))
}

///|
test "url parses malformed and repeated host variables" {
  let malformed = @request.Url::from_text("127.0.{{ip.subnet.1")
  assert_eq(malformed.host(), Some(["127", "0", "{{ip", "subnet", "1"]))
  let multiple = @request.Url::from_text(
    "{{ip.network_identifier}}.{{ip.subnet}}.1",
  )
  assert_eq(
    multiple.host(),
    Some(["{{ip.network_identifier}}", "{{ip.subnet}}", "1"]),
  )
  let bare = @request.Url::from_text(
    "{{my-protocol}}://{{my-host}}:{{my-port}}",
  )
  assert_eq(bare.protocol(), Some("{{my-protocol}}"))
  assert_eq(bare.host(), Some(["{{my-host}}"]))
  assert_eq(bare.port(), Some(Json::string("{{my-port}}")))
}

///|
test "url parses file protocol host relative and leading paths" {
  let regular = @request.Url::from_text("file://hostname/path/to/file.txt")
  assert_url_parts(
    regular,
    Some("file"),
    Some(["hostname"]),
    None,
    Some(["path", "to", "file.txt"]),
  )
  let relative = @request.Url::from_text("file://../path/to/file")
  assert_eq(relative.host(), Some(["", "", ""]))
  assert_eq(relative.path(), Some(["path", "to", "file"]))
  for raw in ["file:///etc/hosts", "file:////etc/hosts"] {
    let url = @request.Url::from_text(raw)
    assert_eq(url.host(), None)
    assert_eq(url.path(), Some(["etc", "hosts"]))
  }
  let parent = @request.Url::from_text("file:///../etc/hosts")
  assert_eq(parent.host(), None)
  assert_eq(parent.path(), Some(["..", "etc", "hosts"]))
}

///|
test "url extracts path variables once including extensions and unicode" {
  let url = @request.Url::from_text("http://127.0.0.1/:a/:ab.json/:a+b/:a")
  assert_eq(url.variables().count(), 3)
  assert_eq(url.variables().all()[0].key_string(), Some("a"))
  assert_eq(url.variables().all()[1].key_string(), Some("ab"))
  assert_eq(url.variables().all()[2].key_string(), Some("a+b"))
  let invalid = @request.Url::from_text(
    "http://127.0.0.1/:/:./:郵差/:foo-郵差.json",
  )
  assert_eq(invalid.path(), Some([":", ":.", ":郵差", ":foo-郵差.json"]))
  assert_eq(invalid.variables().count(), 2)
  assert_eq(invalid.variables().all()[0].key_string(), Some("郵差"))
  assert_eq(invalid.variables().all()[1].key_string(), Some("foo-郵差"))
}

///|
test "url parses newlines empty port backslashes and left whitespace" {
  let raw = "http://\n:\r@\r.\n:\n/\n/\n?\n=\r#\n"
  let url = @request.Url::from_text(raw)
  assert_eq(url.auth().unwrap().user, Some("\n"))
  assert_eq(url.auth().unwrap().password, Some("\r"))
  assert_eq(url.host(), Some(["\r", "\n"]))
  assert_eq(url.port(), Some(Json::string("\n")))
  assert_eq(url.path(), Some(["\n", "\n"]))
  assert_eq(url.hash(), Some("\n"))
  assert_eq(url.to_string(), raw)
  assert_eq(
    @request.Url::from_text("localhost:/path").port(),
    Some(Json::string("")),
  )
  assert_eq(
    @request.Url::from_text("http://localhost\\foo\\bar").to_string(),
    "http://localhost/foo/bar",
  )
  assert_eq(
    @request.Url::from_text(" \n\t\rhttp://localhost/path\n/name\n ").to_string(),
    "http://localhost/path\n/name\n ",
  )
}

///|
test "url parses ipv6 and complex credentials" {
  let ipv6_local = @request.Url::from_text("http://[::1]/path")
  assert_url_parts(
    ipv6_local,
    Some("http"),
    Some(["[::1]"]),
    None,
    Some(["path"]),
  )
  let ipv6 = @request.Url::from_text(
    "http://user:password@[1080:0:0:0:8:800:200C:417A]:8080",
  )
  assert_eq(ipv6.host(), Some(["[1080:0:0:0:8:800:200C:417A]"]))
  assert_eq(ipv6.port(), Some(Json::string("8080")))
  assert_eq(
    ipv6.to_string(),
    "http://user:password@[1080:0:0:0:8:800:200C:417A]:8080",
  )
  let colons = @request.Url::from_text("http://user:p:a:s:s@localhost")
  assert_eq(colons.auth().unwrap().user, Some("user"))
  assert_eq(colons.auth().unwrap().password, Some("p:a:s:s"))
  let ats = @request.Url::from_text("http://us@r:p@ssword@localhost")
  assert_eq(ats.auth().unwrap().user, Some("us@r"))
  assert_eq(ats.auth().unwrap().password, Some("p@ssword"))
  assert_eq(ats.to_string(), "http://us@r:p@ssword@localhost")
}

///|
test "url preserves repeated query separators and empty entries" {
  let questions = @request.Url::from_text(
    "http://localhost/p/q=foo@bar???&hl=en&src=api&x=2&y=2&z=3&s=",
  )
  assert_eq(questions.query().count(), 7)
  assert_eq(questions.query().all()[0].key(), Some(Json::string("??")))
  assert_eq(questions.get_query_string(), "??&hl=en&src=api&x=2&y=2&z=3&s=")
  for
    raw in [
      "http://localhost?", "http://localhost?&", "http://localhost?&&", "http://localhost?foo&",
      "http://localhost?&foo",
    ] {
    assert_eq(@request.Url::from_text(raw).to_string(), raw)
  }
  let repeated = @request.Url::from_text("http://localhost?foo=bar&&&bar=baz")
  assert_eq(repeated.query().count(), 4)
  assert_eq(repeated.query().all()[1].key(), Some(Json::null()))
  assert_eq(repeated.query().all()[2].key(), Some(Json::null()))
  assert_eq(repeated.to_string(), "http://localhost?foo=bar&&&bar=baz")
}

///|
test "url round trips official raw urls and forces protocol" {
  let raw_urls = [
    "https://user:pass@postman-echo.com/get/?a=1&b=2#heading", "http://google.com/",
    "https://postman-echo.com:9090/", "postman-echo.com/something/somethingelse#yo",
    "http://postman.tech/?a=b&b={{c}}#{{fragment}}", "{{url}}/awesomestuff/endpoint?a=1&b=ghj",
    "{{url}}/somepath/{{alpha}}/{{version}}?yo={{awesome}}&gg=wp#{{fragment}}", "someone@postman.xyz/asdasd",
    "HTTP://Example.com:80/Resource?id=123", "https://localhost:1234/get?param=(key==value)",
    "https://localhost:1234/get?param1=&param2&param3", "https://localhost:1234/get?param1=&&&param2",
    "https://postman-echo.com///get", "https://postman-echo.com////////get/",
  ]
  for raw in raw_urls {
    assert_eq(@request.Url::from_text(raw).to_string(), raw)
  }
  assert_eq(
    @request.Url::from_text("httpbin.org/get?a=1").to_string(
      force_protocol=true,
    ),
    "http://httpbin.org/get?a=1",
  )
  assert_eq(
    @request.Url::from_text("https://httpbin.org/get?a=1").to_string(
      force_protocol=true,
    ),
    "https://httpbin.org/get?a=1",
  )
  assert_eq(@request.Url::from_text("").to_string(), "")
}

///|
test "url object definition supports string host path query and id variables" {
  let definition = Json::object({
    "protocol": Json::string("http"),
    "host": Json::string("postman-echo.com"),
    "port": Json::string("80"),
    "path": Json::string("/:resource"),
    "query": Json::array([
      Json::object({ "key": Json::string("id"), "value": Json::string("123") }),
    ]),
    "variable": Json::array([
      Json::object({
        "id": Json::string("resource"),
        "value": Json::string("post"),
      }),
      Json::object({ "id": Json::string("foo"), "value": Json::string("bar") }),
    ]),
  })
  let url = @request.Url::new(definition)
  assert_eq(url.host(), Some(["postman-echo", "com"]))
  assert_eq(url.path(), Some([":resource"]))
  assert_eq(url.get_path(), "/post")
  assert_eq(url.variables().count(), 2)
  assert_eq(url.to_string(), "http://postman-echo.com:80/post?id=123")
  let slash = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "path": Json::string("/"),
    }),
  )
  assert_eq(slash.path(), Some([""]))
  assert_eq(slash.to_string(), "localhost/")
  let empty = @request.Url::new(
    Json::object({ "host": Json::string("localhost"), "path": Json::string("") }),
  )
  assert_eq(empty.path(), None)
  assert_eq(empty.to_string(), "localhost")
  let repeated = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "path": Json::string("///get"),
    }),
  )
  assert_eq(repeated.path(), Some(["", "", "get"]))
}

///|
test "url object query forms empty values and disabled params" {
  let object_query = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "query": Json::object({
        "foo": Json::string("bar"),
        "empty": Json::null(),
      }),
    }),
  )
  assert_eq(object_query.query().count(), 2)
  assert_eq(object_query.to_string(), "localhost?foo=bar&empty")
  for query in [Json::null(), Json::string("")] {
    let url = @request.Url::new(
      Json::object({ "host": Json::string("localhost"), "query": query }),
    )
    assert_eq(url.query().count(), 0)
    assert_eq(url.to_string(), "localhost")
  }
  let disabled = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "query": Json::array([
        Json::object({
          "key": Json::string("foo"),
          "value": Json::string("bar"),
          "disabled": Json::boolean(true),
        }),
        Json::object({
          "key": Json::string(""),
          "value": Json::null(),
          "disabled": Json::boolean(false),
        }),
      ]),
    }),
  )
  assert_eq(disabled.to_string(), "localhost?")
  let all_disabled = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "query": Json::array([
        Json::object({
          "key": Json::string("foo"),
          "value": Json::string("bar"),
          "disabled": Json::boolean(true),
        }),
        Json::object({
          "key": Json::string(""),
          "value": Json::null(),
          "disabled": Json::boolean(true),
        }),
      ]),
    }),
  )
  assert_eq(all_disabled.to_string(), "localhost")
}

///|
test "url auth empty fields numeric port and query encoding" {
  let null_user = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "auth": Json::object({
        "user": Json::null(),
        "password": Json::string("password"),
      }),
    }),
  )
  assert_eq(null_user.to_string(), ":password@localhost")
  let null_password = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "auth": Json::object({
        "user": Json::string("user"),
        "password": Json::null(),
      }),
    }),
  )
  assert_eq(null_password.to_string(), "user@localhost")
  let empty_auth = @request.Url::new(
    Json::object({ "host": Json::string("localhost"), "auth": Json::object({}) }),
  )
  assert_eq(empty_auth.to_string(), "localhost")
  let numeric = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "port": Json::number(8081),
    }),
  )
  assert_eq(numeric.to_string(), "localhost:8081")
  let encoded = @request.Url::new(
    Json::object({
      "host": Json::string("https://postman-echo.com"),
      "query": Json::array([
        Json::object({
          "key": Json::string("#foo="),
          "value": Json::string("bar =&= {{&baz=}}"),
        }),
      ]),
    }),
  )
  assert_eq(
    encoded.to_string(),
    "https://postman-echo.com?%23foo%3D=bar =%26= {{&baz=}}",
  )
}

///|
test "url resolves only truthy string path variables and preserves suffix" {
  let url = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "path": Json::string("/:alpha/:beta/:gamma/:delta/:epsilon/:phi"),
      "variable": Json::array([
        Json::object({
          "key": Json::string("alpha"),
          "value": Json::string("get"),
        }),
        Json::object({ "key": Json::string("beta"), "value": Json::null() }),
        Json::object({ "key": Json::string("gamma"), "value": Json::number(0) }),
        Json::object({
          "key": Json::string("epsilon"),
          "value": Json::array([]),
        }),
        Json::object({ "key": Json::string("phi"), "value": Json::object({}) }),
      ]),
    }),
  )
  assert_eq(url.get_path(), "/get/:beta/:gamma/:delta/:epsilon/:phi")
  assert_eq(
    url.get_path(unresolved=true),
    "/:alpha/:beta/:gamma/:delta/:epsilon/:phi",
  )
  let suffix = @request.Url::new(
    Json::object({
      "host": Json::string("localhost"),
      "path": Json::string("/:v1/:/:./:郵差/:郵差-郵差.1.json"),
      "variable": Json::array([
        Json::object({ "key": Json::string("v1"), "value": Json::string("foo") }),
        Json::object({
          "key": Json::string("郵差"),
          "value": Json::string("bar"),
        }),
        Json::object({
          "key": Json::string("郵差-郵差"),
          "value": Json::string("baz"),
        }),
      ]),
    }),
  )
  assert_eq(suffix.to_string(), "localhost/foo/:/:./bar/baz.1.json")
}

///|
test "url remote and oauth1 base url rules" {
  assert_eq(@request.Url::from_text("").get_remote(), "")
  assert_eq(
    @request.Url::from_text("https://postman-echo.com:8999/get?w=x%y").get_remote(),
    "postman-echo.com:8999",
  )
  assert_eq(
    @request.Url::from_text("http://postman-echo.com/get").get_remote(
      force_port=true,
    ),
    "postman-echo.com:80",
  )
  assert_eq(
    @request.Url::from_text("https://postman-echo.com/get").get_remote(
      force_port=true,
    ),
    "postman-echo.com:443",
  )
  assert_eq(
    @request.Url::from_text("postman-echo.com/get").get_remote(force_port=true),
    "postman-echo.com:80",
  )
  assert_eq(
    @request.Url::from_text("HTTP://Example.com:80/Resource?id=123").get_oauth1_base_url(),
    "http://example.com/Resource",
  )
  assert_eq(
    @request.Url::from_text("https://postman-echo.com:8443/auth/oauth1").get_oauth1_base_url(),
    "https://postman-echo.com:8443/auth/oauth1",
  )
  let no_protocol = @request.Url::new(
    Json::object({
      "host": Json::string("postman-echo.com"),
      "path": Json::string("/auth/oauth1"),
    }),
  )
  assert_eq(
    no_protocol.get_oauth1_base_url(),
    "http://postman-echo.com/auth/oauth1",
  )
  let separated = @request.Url::new(
    Json::object({
      "protocol": Json::string("https://"),
      "host": Json::string("postman-echo.com"),
      "path": Json::string("/auth/oauth1"),
    }),
  )
  assert_eq(
    separated.get_oauth1_base_url(),
    "https://postman-echo.com/auth/oauth1",
  )
}

///|
test "url query editing path with query and object conversion" {
  let url = @request.Url::from_text("")
  url.add_query_params("hasOwnProperty=0&alpha=foo&beta=bar&gamma=baz")
  assert_eq(url.query().count(), 4)
  assert_eq(url.query().all()[0].key(), Some(Json::string("hasOwnProperty")))
  url.remove_query_params(["alpha", "gamma"])
  assert_eq(url.get_query_string(), "hasOwnProperty=0&beta=bar")
  url.remove_query_params(["beta"])
  assert_eq(url.get_query_string(), "hasOwnProperty=0")
  let path = @request.Url::from_text("https://postman-echo.com/getbaz?foo=bar")
  assert_eq(path.get_path_with_query(), "/getbaz?foo=bar")
  assert_eq(@request.Url::from_text("example.com").get_path_with_query(), "/")
  let disabled = @request.Url::new(
    Json::object({
      "host": Json::string("example.com"),
      "path": Json::array([Json::string("blah")]),
      "query": Json::array([
        Json::object({
          "key": Json::string("user"),
          "value": Json::string("x"),
          "disabled": Json::boolean(true),
        }),
      ]),
    }),
  )
  assert_eq(disabled.get_path_with_query(), "/blah")
  let object = @request.Url::from_text(
    "http://127.0.0.1/hello/world/?query=param&query2=param2#test-api",
  )
  let values = object.query().to_object()
  assert_eq(values.get("query"), Some(Json::string("param")))
  assert_eq(values.get("query2"), Some(Json::string("param2")))
}

///|
test "url json includes empty lists and preserves query whitespace" {
  let url = @request.Url::from_text("google.com?param=https://fb.com")
  assert_eq(
    url.to_json(),
    Json::object({
      "host": Json::array([Json::string("google"), Json::string("com")]),
      "query": Json::array([
        Json::object({
          "key": Json::string("param"),
          "value": Json::string("https://fb.com"),
        }),
      ]),
      "variable": Json::array([]),
    }),
  )
  let spaces = @request.Url::from_text(
    "https://postman-echo.com/get?foo1  =bar1  &foo2  =bar2  ",
  )
  assert_eq(spaces.query().all()[0].key(), Some(Json::string("foo1  ")))
  assert_eq(spaces.query().all()[0].value(), Some(Json::string("bar1  ")))
  assert_eq(spaces.query().all()[1].value(), Some(Json::string("bar2  ")))
  let empty = @request.Url::from_text("")
  assert_eq(empty.query().count(), 0)
  assert_eq(empty.variables().count(), 0)
  assert_eq(empty.get_host(), "")
  match empty.to_json() {
    Json::Object(fields) =>
      assert_eq(fields.get("query"), Some(Json::array([])))
    _ => abort("url JSON must be an object")
  }
}

///|
test "url update replaces prior definition and rejects invalid input" {
  let url = @request.Url::from_text("http://localhost/old?a=1")
  url.update(Json::string("https://example.com/new?b=2"))
  assert_eq(url.to_string(), "https://example.com/new?b=2")
  url.update(Json::array([]))
  assert_eq(url.to_string(), "https://example.com/new?b=2")
  url.update(
    Json::object({
      "host": Json::string("other.example"),
      "path": Json::string("/"),
    }),
  )
  assert_eq(url.to_string(), "other.example/")
  assert_eq(url.query().count(), 0)
}

///|
test "url parser handles long linear input without backtracking" {
  let long_host = "a".repeat(5000) + "." + "b".repeat(5000) + ".com"
  let host_url = @request.Url::from_text(long_host)
  assert_eq(host_url.host().unwrap().length(), 3)
  assert_eq(host_url.host().unwrap()[0].length(), 5000)
  let long_path = "https://postman-echo.com/" + "x".repeat(50000)
  let path_url = @request.Url::from_text(long_path)
  assert_eq(path_url.path().unwrap()[0].length(), 50000)
  let long_query = "postman-echo.com?" + "k=v&".repeat(2000)
  let query_url = @request.Url::from_text(long_query)
  assert_eq(query_url.query().count(), 2001)
  let long_hash = "https://postman-echo.com#" + "h".repeat(50000)
  assert_eq(@request.Url::from_text(long_hash).hash().unwrap().length(), 50000)
}

///|
test "url preserves empty separators and treats falsy ports as absent remotely" {
  for
    raw in [
      "http://@localhost", "http://:@localhost", "localhost:/path", "localhost#",
    ] {
    assert_eq(@request.Url::from_text(raw).to_string(), raw)
  }
  assert_eq(
    @request.Url::from_text("localhost:/path").get_remote(),
    "localhost",
  )
  assert_eq(
    @request.Url::from_text("localhost:/path").get_remote(force_port=true),
    "localhost:80",
  )
  let null_port = @request.Url::new(
    Json::object({ "host": Json::string("localhost"), "port": Json::null() }),
  )
  assert_eq(null_port.to_string(), "localhost")
  assert_eq(null_port.get_remote(), "localhost")
  let zero_port = @request.Url::new(
    Json::object({ "host": Json::string("localhost"), "port": Json::number(0) }),
  )
  assert_eq(zero_port.to_string(), "localhost:0")
  assert_eq(zero_port.get_remote(), "localhost:0")
}

///|
test "url raw-only object keeps document address while strict sdk stays empty" {
  let raw = "https://example.com/users/7?view=full#part"
  let url = @request.Url::new(Json::object({ "raw": Json::string(raw) }))
  assert_eq(url.to_string(), raw)
  assert_eq(
    url.to_sdk_json(),
    Json::object({ "query": Json::array([]), "variable": Json::array([]) }),
  )
  assert_false(@property.json_object_has(url.to_sdk_json(), "raw"))
  assert_eq(
    @property.json_object_get(url.to_document_json(), "raw"),
    Some(Json::string(raw)),
  )
  assert_eq(url.query().count(), 0)
  assert_eq(url.variables().count(), 0)
  url.add_query_params("a=1")
  let sdk_after_edit = url.to_sdk_json()
  let query_count = match @property.json_object_get(sdk_after_edit, "query") {
    Some(Json::Array(items)) => items.length()
    _ => -1
  }
  assert_eq(query_count, 1)
  assert_false(@property.json_object_has(url.to_document_json(), "raw"))
  assert_eq(url.to_string(), "?a=1")
}

///|
test "url explicit components win over raw and editing invalidates stale raw" {
  let url = @request.Url::new(
    Json::object({
      "raw": Json::string("https://raw.example/x?old=1"),
      "host": Json::string("explicit.example"),
      "path": Json::string("/explicit"),
      "query": Json::string("q=1"),
    }),
  )
  let sdk = url.to_sdk_json()
  assert_eq(
    @property.json_object_get(sdk, "host"),
    Some(Json::array([Json::string("explicit"), Json::string("example")])),
  )
  assert_eq(
    @property.json_object_get(sdk, "path"),
    Some(Json::array([Json::string("explicit")])),
  )
  assert_eq(url.to_string(), "explicit.example/explicit?q=1")
  assert_eq(
    @property.json_object_get(url.to_document_json(), "raw"),
    Some(Json::string("https://raw.example/x?old=1")),
  )
  url.add_query_params("b=2")
  let edited = url.to_sdk_json()
  assert_eq(url.get_host(), "explicit.example")
  let edited_query_count = match @property.json_object_get(edited, "query") {
    Some(Json::Array(items)) => items.length()
    _ => -1
  }
  assert_eq(edited_query_count, 2)
  assert_false(@property.json_object_has(url.to_document_json(), "raw"))
}

///|
test "url strict sdk preserves explicit null components and object path segments" {
  let nulls = @request.Url::new(
    Json::object({
      "auth": Json::null(),
      "protocol": Json::null(),
      "port": Json::null(),
      "path": Json::null(),
      "hash": Json::null(),
      "host": Json::null(),
      "query": Json::null(),
      "variable": Json::null(),
    }),
  )
  let null_sdk = nulls.to_sdk_json()
  for key in ["auth", "protocol", "port", "path", "hash", "host"] {
    assert_eq(@property.json_object_get(null_sdk, key), Some(Json::null()))
  }
  assert_eq(@property.json_object_get(null_sdk, "query"), Some(Json::array([])))
  assert_eq(
    @property.json_object_get(null_sdk, "variable"),
    Some(Json::array([])),
  )
  let segmented = @request.Url::new(
    Json::object({
      "host": Json::string("example.com"),
      "path": Json::array([
        Json::string("users"),
        Json::object({
          "type": Json::string("string"),
          "value": Json::string("7"),
          "x-extra": Json::number(1),
        }),
        Json::string("details"),
      ]),
    }),
  )
  let segment_sdk = segmented.to_sdk_json()
  assert_eq(
    @property.json_object_get(segment_sdk, "path"),
    Some(
      Json::array([
        Json::string("users"),
        Json::object({
          "type": Json::string("string"),
          "value": Json::string("7"),
          "x-extra": Json::number(1),
        }),
        Json::string("details"),
      ]),
    ),
  )
  assert_eq(segmented.get_path(), "/users/7/details")
}
