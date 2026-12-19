///|
test "url match pattern parses protocols hosts ports and invalid forms" {
  let pattern = @request.UrlMatchPattern::from_text(
    "http+https+ftp+file://*:*/*",
  )
  assert_eq(pattern.get_protocols(), ["http", "https", "ftp", "file"])
  assert_true(pattern.matches_url("http://example.com:8080/foo"))
  assert_true(pattern.matches_url("https://example.com/foo"))
  assert_false(
    @request.UrlMatchPattern::from_text("http+foo://*/*").matches_url(
      "http://example.com/",
    ),
  )
  for
    invalid in [
      "http://www.google.com", "http://*foo/bar", "http://foo.*.bar/baz", "http:/bar",
      "foo://*", "http://*:123abc/",
    ] {
    assert_false(
      @request.UrlMatchPattern::from_text(invalid).matches_url(
        "http://www.google.com/",
      ),
    )
  }
  assert_eq(@request.UrlMatchPattern::empty().to_string(), "<all_urls>")
  assert_true(
    @request.UrlMatchPattern::empty().matches_url("https://example.com/"),
  )
}

///|
test "url match pattern host suffix glob paths and default ports" {
  let suffix = @request.UrlMatchPattern::from_text(
    "https://*.example.com/foo?bar*",
  )
  assert_true(suffix.test_host("example.com"))
  assert_true(suffix.test_host("www.example.com"))
  assert_false(suffix.test_host("badexample.com"))
  assert_true(suffix.test_path("/fooabar/baz"))
  assert_false(suffix.test_path("/foo/baz"))
  assert_true(suffix.matches_url("https://www.example.com/fooabar/baz"))
  assert_false(suffix.matches_url("http://www.example.com/fooabar/baz"))
  let http = @request.UrlMatchPattern::from_text("http://*/*")
  assert_true(http.test_port(None, protocol="http"))
  assert_true(http.test_port(Some("80"), protocol="http"))
  assert_false(http.test_port(Some("8080"), protocol="http"))
  let wildcard = @request.UrlMatchPattern::from_text("*://*:*/*")
  assert_true(wildcard.test_port(Some("0")))
  assert_true(wildcard.test_port(Some("8080")))
  assert_true(http.test_port(None))
  assert_false(http.test_port(Some("443")))
}

///|
test "url match pattern updates cache and list matches any member" {
  let pattern = @request.UrlMatchPattern::from_text("http://foo.com/*")
  assert_true(pattern.matches_url("http://foo.com"))
  pattern.update(
    Json::object({ "pattern": Json::string("http://foo.com/bar*") }),
  )
  assert_false(pattern.matches_url("http://foo.com"))
  assert_true(pattern.matches_url("http://foo.com/bar"))
  let list = @request.UrlMatchPatternList::new(values=[
    Json::string("https://google.com/*"),
    Json::string("https://example.com/*"),
  ])
  assert_true(list.matches_url("https://google.com"))
  assert_true(list.matches_url("https://example.com:443/path"))
  assert_false(list.matches_url("https://foo.com"))
  assert_eq(@request.UrlMatchPatternList::new().to_json(), Json::array([]))
  assert_eq(
    pattern.to_json(),
    Json::object({ "pattern": Json::string("http://foo.com/bar*") }),
  )
}

///|
test "description content mime update and empty stringification" {
  let description = @request.Description::from_text("Hello", type_="text/html")
  assert_eq(description.to_string(), "Hello")
  assert_eq(description.mime_type(), Some("text/html"))
  assert_eq(description.content(), Some(Json::string("Hello")))
  description.update(Json::object({ "content": Json::string("Updated") }))
  assert_eq(description.to_string(), "Updated")
  assert_eq(description.mime_type(), Some("text/plain"))
  assert_eq(@request.Description::new(Json::object({})).to_string(), "")
  assert_eq(
    description.to_json(),
    Json::object({
      "content": Json::string("Updated"),
      "type": Json::string("text/plain"),
    }),
  )
}

///|
test "version parses semver components build and empty definitions" {
  let version = @request.Version::from_text("3.1.4-pi+rounded")
  assert_eq(version.major(), Some(3))
  assert_eq(version.minor(), Some(1))
  assert_eq(version.patch(), Some(4))
  assert_eq(version.raw(), Some("3.1.4-pi+rounded"))
  assert_eq(version.string(), Some("3.1.4-pi"))
  assert_eq(version.prerelease(), Some(["pi"]))
  assert_eq(version.build(), Some(["rounded"]))
  let zero = @request.Version::from_text("0.0.0")
  assert_eq(zero.to_string(), Some("0.0.0"))
  assert_eq(zero.prerelease(), Some([]))
  assert_eq(zero.build(), Some([]))
  zero.set(Json::null())
  assert_eq(zero.to_string(), None)
  assert_eq(zero.to_json(), Json::object({}))
  assert_eq(@request.Version::from_text("").to_string(), None)
}

///|
test "cookie parses attributes extensions and host only" {
  let raw = "GAPS=lol;Path=/;Expires=Sun, 04-Feb-2018 14:18:27 GMT;Secure;HttpOnly;Priority=HIGH"
  let parsed = @request.Cookie::parse(raw)
  match parsed {
    Json::Object(fields) => {
      assert_eq(fields.get("key"), Some(Json::string("GAPS")))
      assert_eq(fields.get("value"), Some(Json::string("lol")))
      assert_eq(fields.get("secure"), Some(Json::boolean(true)))
      assert_eq(fields.get("httpOnly"), Some(Json::boolean(true)))
      match fields.get("extensions") {
        Some(Json::Array(items)) => {
          assert_eq(items.length(), 1)
          assert_eq(
            items[0],
            Json::object({
              "key": Json::string("Priority"),
              "value": Json::string("HIGH"),
            }),
          )
        }
        _ => abort("expected one cookie extension")
      }
    }
    _ => abort("cookie parse must return an object")
  }
  let cookie = @request.Cookie::from_text("foo=bar;domain=postman-echo.com")
  assert_eq(cookie.name(), Some("foo"))
  assert_eq(cookie.domain(), Some("postman-echo.com"))
  assert_eq(cookie.host_only(), None)
  assert_eq(
    @request.Cookie::split_param("foo=\"bar\""),
    (Json::string("foo"), Json::string("bar")),
  )
}

///|
test "cookie ensures uri encoding handles malformed values and unparses" {
  let malformed = @request.Cookie::from_text("foo=%E0%A4%A")
  assert_eq(malformed.value(), Some("%25E0%25A4%25A"))
  assert_eq(malformed.value_of(), "%E0%A4%A")
  let spaced = @request.Cookie::new(
    Json::object({
      "name": Json::string("foo"),
      "value": Json::string("hello world"),
    }),
  )
  assert_eq(spaced.value_of(), "hello world")
  assert_eq(@request.Cookie::unparse_single(spaced), "foo=hello%20world")
  let unnamed = @request.Cookie::new(
    Json::object({ "value": Json::string("bar") }),
  )
  assert_eq(@request.Cookie::unparse_single(unnamed), "bar")
  assert_eq(
    @request.Cookie::unparse([spaced, unnamed]),
    "foo=hello%20world; bar",
  )
  assert_eq(@request.Cookie::unparse([]), "")
}

///|
test "cookie formats date max age domain security and extensions" {
  let dated = @request.Cookie::new(
    Json::object({
      "name": Json::string("foo"),
      "value": Json::string("fooTest"),
      "expires": Json::string("14 Jun 2017 00:00:00 PDT"),
    }),
  )
  assert_eq(
    dated.to_string(),
    "foo=fooTest; Expires=Wed, 14 Jun 2017 07:00:00 GMT",
  )
  let full = @request.Cookie::new(
    Json::object({
      "name": Json::string("foo"),
      "value": Json::string("bar"),
      "domain": Json::string("example.com"),
      "path": Json::string("/"),
      "hostOnly": Json::boolean(false),
      "maxAge": Json::number(1502442248),
      "secure": Json::boolean(true),
      "httpOnly": Json::boolean(true),
    }),
  )
  assert_eq(
    full.to_string(),
    "foo=bar; Max-Age=1502442248; Domain=example.com; Path=/; Secure; HttpOnly",
  )
  let extensions = @request.Cookie::from_text(
    "foo=bar; Secure; =1; e2=2; e3=; e4; e5",
  )
  assert_eq(extensions.to_string(), "foo=bar; Secure; =1; e2=2; e3=; e4; e5")
}

///|
test "certificate matches https only and redacts embedded source values" {
  let certificate = @request.Certificate::new(
    Json::object({
      "matches": Json::array([
        Json::string("https://google.com/*"),
        Json::string("https://*.example.com/*"),
      ]),
      "key": Json::object({
        "src": Json::string("/key"),
        "value": Json::string("secret"),
      }),
      "cert": Json::object({
        "src": Json::string("/cert"),
        "value": Json::string("secret"),
      }),
      "pfx": Json::object({
        "src": Json::string("/pfx"),
        "value": Json::string("secret"),
      }),
      "passphrase": Json::string("passphrase"),
    }),
  )
  assert_true(certificate.can_apply_to("https://google.com"))
  assert_true(certificate.can_apply_to("https://www.example.com"))
  assert_false(certificate.can_apply_to("http://google.com"))
  assert_false(certificate.can_apply_to("https://other.com"))
  assert_false(certificate.can_apply_to(""))
  match certificate.to_json() {
    Json::Object(fields) =>
      for key in ["key", "cert", "pfx"] {
        match fields.get(key) {
          Some(Json::Object(source)) => assert_false(source.contains("value"))
          _ => abort("certificate source must be an object")
        }
      }
    _ => abort("certificate JSON must be an object")
  }
}

///|
test "certificate omits absent sources and preserves generated identity" {
  let certificate = @request.Certificate::new(Json::object({}))
  match certificate.to_json() {
    Json::Object(fields) => {
      assert_true(fields.get("id") is Some(_))
      for key in ["key", "cert", "pfx"] {
        assert_false(fields.contains(key))
      }
    }
    _ => abort("empty certificate must serialize to an object")
  }
}

///|
test "certificate list resolves first matching certificate and ports" {
  let list = @request.CertificateList::new(values=[
    Json::object({
      "id": Json::string("one"),
      "matches": Json::array([Json::string("https://*.google.com/*")]),
    }),
    Json::object({
      "id": Json::string("two"),
      "matches": Json::array([Json::string("https://example.com:8080/*")]),
    }),
  ])
  assert_true(list.resolve_one("https://www.google.com") is Some(_))
  assert_true(list.resolve_one("https://example.com:8080") is Some(_))
  assert_true(list.resolve_one("https://example.com:443") is None)
  assert_true(list.resolve_one("https://none.com") is None)
}

///|
test "proxy config defaults protocol updates and proxy url escaping" {
  let proxy = @request.ProxyConfig::new(Json::object({}))
  assert_eq(proxy.pattern(), "http+https://*:*/*")
  assert_eq(proxy.get_protocols(), ["http", "https"])
  assert_eq(proxy.get_proxy_url(), "http://:8080")
  proxy.update(
    Json::object({
      "host": Json::string("https://proxy.com/path"),
      "port": Json::number(9090),
      "protocol": Json::string("socks5"),
      "authenticate": Json::boolean(true),
      "username": Json::string("#@?:"),
      "password": Json::string("#@?:"),
    }),
  )
  assert_eq(proxy.host(), "proxy.com")
  assert_eq(
    proxy.get_proxy_url(),
    "socks5://%23%40%3F%3A:%23%40%3F%3A@proxy.com:9090",
  )
  proxy.update_protocols(["https", "foo", "https", "http"])
  assert_eq(proxy.get_protocols(), ["http", "https"])
  proxy.update_protocols([])
  assert_eq(proxy.get_protocols(), ["http", "https"])
  proxy.update_protocols(["http"])
  assert_eq(proxy.pattern(), "http://*:*/*")
  proxy.update(Json::object({ "protocol": Json::string("invalid") }))
  assert_eq(
    proxy.get_proxy_url(),
    "socks5://%23%40%3F%3A:%23%40%3F%3A@proxy.com:9090",
  )
}

///|
test "proxy config bypass no protocol and list resolution" {
  let proxy = @request.ProxyConfig::new(
    Json::object({
      "host": Json::string("proxy.com"),
      "bypass": Json::array([
        Json::string("http://localhost/*"),
        Json::string("*://*/no-proxy"),
      ]),
    }),
  )
  assert_true(proxy.matches_url("foo.bar.com:3000/path"))
  assert_false(proxy.matches_url("http://localhost/proxy"))
  assert_true(proxy.matches_url("https://localhost"))
  assert_false(proxy.matches_url("https://localhost/no-proxy"))
  assert_false(proxy.matches_url("file://example.com/"))
  let list = @request.ProxyConfigList::new(values=[
    Json::object({
      "host": Json::string("proxy.com"),
      "bypass": Json::array([Json::string("*://localhost/*")]),
    }),
    Json::object({
      "host": Json::string("localhost-proxy.com"),
      "bypass": Json::array([Json::string("*://foo.com/*")]),
    }),
  ])
  assert_eq(
    list.resolve("http://localhost").unwrap().host(),
    "localhost-proxy.com",
  )
  assert_eq(list.resolve("http://foo.com").unwrap().host(), "proxy.com")
}

///|
test "proxy config covers official url matrix and authentication absence" {
  let proxy = @request.ProxyConfig::new(
    Json::object({
      "match": Json::string("http://*.google.com/foo*bar"),
      "host": Json::string("proxy.com"),
    }),
  )
  assert_true(proxy.matches_url("http://www.google.com/foo/baz/bar"))
  assert_true(proxy.matches_url("http://docs.google.com/foobar"))
  assert_false(proxy.matches_url("https://docs.google.com/foobar"))
  let exact = @request.ProxyConfig::new(
    Json::object({
      "match": Json::string("http://example.org/foo/bar.html"),
      "host": Json::string("proxy.com"),
    }),
  )
  assert_true(exact.matches_url("http://example.org/foo/bar.html"))
  assert_false(exact.matches_url("http://example.org/foo/other.html"))
  let ip = @request.ProxyConfig::new(
    Json::object({
      "match": Json::string("http://127.0.0.1/*"),
      "host": Json::string("proxy.com"),
    }),
  )
  assert_true(ip.matches_url("http://127.0.0.1/"))
  assert_true(ip.matches_url("http://127.0.0.1/foo/bar.html"))
  assert_false(ip.matches_url("https://127.0.0.1/"))
  let suffix = @request.ProxyConfig::new(
    Json::object({
      "match": Json::string("http://*.0.0.1/"),
      "host": Json::string("proxy.com"),
    }),
  )
  assert_true(suffix.matches_url("http://127.0.0.1/"))
  assert_true(suffix.matches_url("http://125.0.0.1/"))
  let auth = @request.ProxyConfig::new(
    Json::object({
      "host": Json::string("proxy.com"),
      "authenticate": Json::boolean(true),
      "password": Json::string("password"),
    }),
  )
  assert_eq(auth.get_proxy_url(), "http://:password@proxy.com:8080")
  let empty_password = @request.ProxyConfig::new(
    Json::object({
      "host": Json::string("proxy.com"),
      "authenticate": Json::boolean(true),
      "username": Json::string("user"),
    }),
  )
  assert_eq(empty_password.get_proxy_url(), "http://user@proxy.com:8080")
  let empty_auth = @request.ProxyConfig::new(
    Json::object({
      "host": Json::string("proxy.com"),
      "authenticate": Json::boolean(true),
    }),
  )
  assert_eq(empty_auth.get_proxy_url(), "http://proxy.com:8080")
}

///|
test "proxy config list official matching matrix and disabled filtering" {
  let list = @request.ProxyConfigList::new(values=[
    Json::object({
      "match": Json::string("http+https://mail.google.com/*"),
      "host": Json::string("mail-proxy"),
    }),
    Json::object({
      "match": Json::string("https://*.google.com/foo*bar"),
      "host": Json::string("google-proxy"),
    }),
    Json::object({
      "match": Json::string("http://*/foo*"),
      "host": Json::string("foo-proxy"),
      "disabled": Json::boolean(true),
    }),
  ])
  assert_eq(
    list.resolve("http://mail.google.com/foo").unwrap().host(),
    "mail-proxy",
  )
  assert_eq(
    list.resolve("https://mail.google.com/foo").unwrap().host(),
    "mail-proxy",
  )
  assert_eq(
    list.resolve("https://www.google.com/foo/baz/bar").unwrap().host(),
    "google-proxy",
  )
  assert_eq(
    list.resolve("https://docs.google.com/foobar").unwrap().host(),
    "google-proxy",
  )
  assert_true(list.resolve("http://docs.google.com/foobar") is None)
  assert_true(list.resolve("http://example.com/foo") is None)
  assert_true(list.resolve("https://example.com/foo") is None)
}

///|
test "encoding helpers round trip utf8 percent and base64" {
  assert_eq(@request.percent_encode_component("#@?:"), "%23%40%3F%3A")
  assert_eq(
    @request.percent_decode("%E5%93%8D%E5%BA%94.json"),
    Some("响应.json"),
  )
  assert_eq(@request.percent_decode("%E0%A4%A"), None)
  let bytes = [0x55, 0x54, 0x46, 0x2D, 0x38]
  let encoded = @request.base64_encode(bytes)
  assert_eq(@request.base64_decode(encoded), Some(bytes))
  assert_eq(@request.base64_decode("not-base64"), None)
}
