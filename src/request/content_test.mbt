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
test "description constructor accepts empty strings, objects, nulls and extensions" {
  let empty = @request.Description::new(Json::string(""))
  assert_eq(empty.content(), Some(Json::string("")))
  assert_eq(empty.mime_type(), Some("text/plain"))
  assert_eq(empty.to_string(), "")
  let empty_object = @request.Description::new(Json::object({}))
  assert_eq(empty_object.content(), None)
  assert_eq(empty_object.mime_type(), Some("text/plain"))
  assert_eq(
    empty_object.to_json(),
    Json::object({ "type": Json::string("text/plain") }),
  )
  let null_content = @request.Description::new(
    Json::object({
      "content": Json::null(),
      "type": Json::string("text/plain"),
      "x-extra": Json::string("kept"),
    }),
  )
  assert_eq(null_content.content(), Some(Json::null()))
  assert_eq(null_content.to_string(), "")
  let json = null_content.to_json()
  assert_eq(@property.json_object_get(json, "content"), Some(Json::null()))
  assert_eq(
    @property.json_object_get(json, "x-extra"),
    Some(Json::string("kept")),
  )
  let absent = @request.Description::new(Json::null())
  assert_eq(absent.content(), None)
  assert_eq(absent.mime_type(), None)
  assert_eq(absent.to_json(), Json::object({}))
  let non_string = @request.Description::new(
    Json::object({ "content": Json::number(42) }),
  )
  assert_eq(non_string.content(), Some(Json::number(42)))
  assert_eq(non_string.mime_type(), Some("text/plain"))
  assert_eq(non_string.to_string(), "42")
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
test "version semver 7.7.1 normalization prerelease build and invalid resets" {
  let leading_v = @request.Version::from_text("v1.0.1")
  assert_eq(leading_v.raw(), Some("v1.0.1"))
  assert_eq(leading_v.string(), Some("1.0.1"))
  assert_eq(leading_v.to_string(), Some("1.0.1"))
  assert_eq(leading_v.major(), Some(1))
  assert_eq(leading_v.minor(), Some(0))
  assert_eq(leading_v.patch(), Some(1))
  assert_eq(leading_v.prerelease(), Some([]))
  assert_eq(leading_v.build(), Some([]))
  assert_eq(
    leading_v.to_json(),
    Json::object({
      "raw": Json::string("v1.0.1"),
      "major": Json::number(1),
      "minor": Json::number(0),
      "patch": Json::number(1),
      "prerelease": Json::array([]),
      "build": Json::array([]),
      "string": Json::string("1.0.1"),
    }),
  )
  let pre = @request.Version::from_text("1.2.3-beta.2+test.z")
  assert_eq(pre.prerelease(), Some(["beta", "2"]))
  assert_eq(pre.build(), Some(["test", "z"]))
  assert_eq(pre.string(), Some("1.2.3-beta.2"))
  assert_eq(pre.to_string(), Some("1.2.3-beta.2"))
  match pre.to_json() {
    Json::Object(fields) => {
      assert_eq(fields.get("prerelease"), Some(Json::string("beta,2")))
      assert_eq(fields.get("build"), Some(Json::string("test,z")))
      assert_eq(fields.get("string"), Some(Json::string("1.2.3-beta.2")))
      assert_eq(fields.get("raw"), Some(Json::string("1.2.3-beta.2+test.z")))
    }
    _ => abort("version object")
  }
  let from_object = @request.Version::new(
    Json::object({
      "major": Json::number(1),
      "minor": Json::number(2),
      "patch": Json::number(3),
      "prerelease": Json::array([Json::string("beta"), Json::string("2")]),
      "build": Json::array([Json::string("test"), Json::string("z")]),
      "string": Json::string("custom"),
    }),
  )
  assert_eq(from_object.prerelease(), Some(["beta", "2"]))
  assert_eq(from_object.build(), Some(["test", "z"]))
  assert_eq(from_object.string(), Some("custom"))
  match from_object.to_json() {
    Json::Object(fields) => {
      assert_eq(fields.get("prerelease"), Some(Json::string("beta,2")))
      assert_eq(fields.get("build"), Some(Json::string("test,z")))
      assert_eq(fields.get("string"), Some(Json::string("custom")))
    }
    _ => abort("version from object")
  }
  for
    text in [
      "01.2.3", "1.02.3", "1.2.03", "1.2.3.4", "1.2", "1.2.3-", "1.2.3+", "1.2.3-a..b",
      "1.2.3-01",
    ] {
    let invalid = @request.Version::from_text(text)
    assert_true(invalid.major() is None, msg=text)
    assert_true(invalid.to_string() is None, msg=text)
    assert_eq(invalid.to_json(), Json::object({}), msg=text)
  }
  let reset = @request.Version::from_text("1.2.3")
  reset.set(Json::string("bad"))
  assert_true(reset.to_string() is None)
  reset.set(Json::string("v2.0.0"))
  assert_eq(reset.to_string(), Some("2.0.0"))
  assert_eq(reset.major(), Some(2))
  reset.set(Json::null())
  assert_true(reset.to_string() is None)
  assert_eq(reset.to_json(), Json::object({}))
  let empty = @request.Version::new(Json::object({}))
  assert_true(empty.to_string() is None)
  assert_eq(empty.to_json(), Json::object({}))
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
test "certificate always emits source objects and preserves generated identity" {
  let certificate = @request.Certificate::new(Json::object({}))
  match certificate.to_json() {
    Json::Object(fields) => {
      assert_true(fields.get("id") is Some(_))
      for key in ["key", "cert", "pfx"] {
        assert_eq(fields.get(key), Some(Json::object({})))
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

///|
test "cookie formats explicit zones iso dates and omits invalid expiry" {
  let est = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("14 Jun 2017 00:00:00 EST"),
    }),
  )
  assert_eq(est.to_string(), "x=v; Expires=Wed, 14 Jun 2017 05:00:00 GMT")
  let iso = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("2017-06-14T00:00:00Z"),
    }),
  )
  assert_eq(iso.to_string(), "x=v; Expires=Wed, 14 Jun 2017 00:00:00 GMT")
  let offset = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("2017-06-14T00:00:00+02:00"),
    }),
  )
  assert_eq(offset.to_string(), "x=v; Expires=Tue, 13 Jun 2017 22:00:00 GMT")
  let rfc = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("Sun, 04-Feb-2018 14:18:27 GMT"),
    }),
  )
  assert_eq(rfc.to_string(), "x=v; Expires=Sun, 04 Feb 2018 14:18:27 GMT")
  let invalid = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("not a date"),
    }),
  )
  assert_eq(invalid.to_string(), "x=v")
  let date_only = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("v"),
      "expires": Json::string("2017-06-14"),
    }),
  )
  assert_eq(date_only.to_string(), "x=v; Expires=Wed, 14 Jun 2017 00:00:00 GMT")
  let preencoded = @request.Cookie::new(
    Json::object({
      "name": Json::string("x"),
      "value": Json::string("hello%20world"),
    }),
  )
  assert_eq(preencoded.value(), Some("hello%20world"))
  assert_eq(
    @request.Cookie::from_text("x=%E0%A4%A").value(),
    Some("%25E0%25A4%25A"),
  )
}

///|
test "certificate updates partial fields and resolves url objects" {
  let certificate = @request.Certificate::new(
    Json::object({
      "name": Json::string("old"),
      "matches": Json::array([Json::string("https://a.example/*")]),
      "key": Json::string("/key"),
      "cert": Json::object({ "src": Json::string("/cert") }),
      "pfx": Json::string("/pfx"),
      "passphrase": Json::string("pw"),
    }),
  )
  match certificate.to_json() {
    Json::Object(fields) => {
      assert_eq(
        fields.get("key"),
        Some(Json::object({ "src": Json::string("/key") })),
      )
      assert_eq(fields.get("passphrase"), Some(Json::string("pw")))
    }
    _ => abort("certificate JSON must be an object")
  }
  certificate.update(
    Json::object({
      "name": Json::string("new"),
      "matches": Json::array([Json::string("https://b.example/*")]),
      "key": Json::null(),
    }),
  )
  assert_eq(
    @property.json_object_get(certificate.to_json(), "name"),
    Some(Json::string("new")),
  )
  assert_true(certificate.can_apply_to("https://b.example/path"))
  assert_false(certificate.can_apply_to("https://a.example/path"))
  assert_true(
    certificate.can_apply_to_url(
      @request.Url::from_text("https://b.example/path"),
    ),
  )
  match certificate.to_json() {
    Json::Object(fields) => {
      assert_eq(fields.get("key"), Some(Json::object({ "src": Json::null() })))
      assert_eq(fields.get("cert"), Some(Json::object({})))
      assert_eq(fields.get("pfx"), Some(Json::object({})))
      assert_eq(fields.get("passphrase"), Some(Json::string("pw")))
    }
    _ => abort("certificate JSON must be an object")
  }
  certificate.update(Json::object({ "matches": Json::null() }))
  match certificate.to_json() {
    Json::Object(fields) => assert_eq(fields.get("matches"), Some(Json::null()))
    _ => abort("certificate JSON must be an object")
  }
  let list = @request.CertificateList::new(values=[
    Json::object({
      "id": Json::string("a"),
      "matches": Json::array([Json::string("https://a.example/*")]),
    }),
    Json::object({
      "id": Json::string("b"),
      "matches": Json::array([Json::string("https://b.example/*")]),
    }),
  ])
  assert_eq(
    @property.json_object_get(
      list
      .resolve_one_url(@request.Url::from_text("https://b.example/path"))
      .unwrap()
      .to_json(),
      "id",
    ),
    Some(Json::string("b")),
  )
}

///|
test "proxy credentials use uri component encoding and resolve url objects" {
  let proxy = @request.ProxyConfig::new(
    Json::object({
      "host": Json::string("proxy.example"),
      "authenticate": Json::boolean(true),
      "username": Json::string("a%20b"),
      "password": Json::string("x y"),
    }),
  )
  assert_eq(proxy.get_proxy_url(), "http://a%2520b:x%20y@proxy.example:8080")
  let target = @request.Url::from_text("https://example.com/path")
  assert_true(proxy.matches_url_object(target))
  let list = @request.ProxyConfigList::new(values=[
    Json::object({
      "id": Json::string("a"),
      "host": Json::string("p1"),
      "match": Json::string("https://a.example/*"),
    }),
    Json::object({
      "id": Json::string("b"),
      "host": Json::string("p2"),
      "match": Json::string("https://example.com/*"),
    }),
  ])
  assert_eq(list.resolve_url(target).unwrap().host(), "p2")
}

///|
test "T1 cookie stringify exposes static SDK spelling" {
  let fixtures : Array[(Json, String)] = [
    ({ "name": "foo", "value": "fooTest" }, "foo=fooTest"),
    (
      {
        "name": "foo",
        "value": "fooTest",
        "expires": "14 Jun 2017 00:00:00 PDT",
      },
      "foo=fooTest; Expires=Wed, 14 Jun 2017 07:00:00 GMT",
    ),
    (
      { "name": "foo", "value": "fooTest", "httpOnly": true, "secure": true },
      "foo=fooTest; Secure; HttpOnly",
    ),
    (
      { "name": "foo", "value": "fooTest", "maxAge": 1502442248 },
      "foo=fooTest; Max-Age=1502442248",
    ),
    (
      {
        "domain": ".httpbin.org",
        "expires": 1502442248,
        "hostOnly": false,
        "httpOnly": false,
        "name": "foo",
        "path": "/",
        "secure": false,
        "session": false,
        "value": "fooTest",
      },
      "foo=fooTest; Expires=1502442248; Domain=.httpbin.org; Path=/",
    ),
  ]
  for fixture in fixtures {
    assert_eq(
      @request.Cookie::stringify(@request.Cookie::new(fixture.0)),
      fixture.1,
    )
  }
}
