///|
test "SDK pattern fixed first-star and later quantifier semantics" {
  // The SDK's later * quantifies the preceding literal, unlike the legacy
  // full-glob contract; both are intentionally available.
  let pattern = @request.UrlMatchPattern::from_text("https://example.com/*a*b")
  assert_true(pattern.test_sdk_path("/xyzb"))
  assert_false(pattern.test_path("/xyzb"))
  assert_true(pattern.matches_sdk_url("https://example.com/xyzb"))
  assert_false(pattern.matches_url("https://example.com/xyzb"))
  let literal = @request.UrlMatchPattern::from_text("https://example.com/a*.*")
  assert_true(literal.test_sdk_path("/aZZb"))
  assert_true(literal.test_sdk_path("/a..."))
  assert_true(literal.test_sdk_path("/a"))
  let question = @request.UrlMatchPattern::from_text("https://example.com/a*?*")
  assert_true(question.test_sdk_path("/a💩"))
  for separator in ["\n", "\r", "\u{2028}", "\u{2029}"] {
    assert_false(question.test_sdk_path("/a" + separator))
  }
}

///|
test "SDK pattern validates duplicate and wildcard protocols and malformed paths" {
  let duplicate = @request.UrlMatchPattern::from_text(
    "http+http://example.com/*",
  )
  assert_eq(duplicate.get_sdk_protocols(), ["http"])
  assert_true(duplicate.matches_sdk_url("http://example.com/a"))
  assert_false(duplicate.matches_url("http://example.com/a"))
  let wildcard = @request.UrlMatchPattern::from_text("*+https://example.com/*")
  assert_eq(wildcard.get_sdk_protocols(), ["*", "https"])
  assert_true(wildcard.matches_sdk_url("ftp://example.com/a"))
  for
    p in [
      "http+*://example.com/*", "https://a:b:22/*", "https://[::1]/*", "https://example.com/a\n",
    ] {
    let pattern = @request.UrlMatchPattern::from_text(p)
    assert_eq(pattern.get_sdk_protocols(), [])
    assert_false(pattern.matches_sdk_url("https://example.com/a"))
    let invalid = try {
      ignore(pattern.test_sdk_path("/a"))
      false
    } catch {
      @request.SdkUrlPatternError::InvalidPattern => true
      _ => false
    }
    assert_true(invalid)
  }
  let invalid = @request.UrlMatchPattern::from_text("https://example.com/a**b")
  let syntax_error = try {
    ignore(invalid.matches_sdk_url("http://x"))
    false
  } catch {
    @request.SdkUrlPatternError::InvalidRegexp => true
    _ => false
  }
  assert_true(syntax_error)
  let list = @request.UrlMatchPatternList::new(values=[
    Json::string("<all_urls>"),
    Json::string("https://example.com/a**b"),
  ])
  let list_syntax_error = try {
    ignore(list.matches_sdk_url("https://example.com/"))
    false
  } catch {
    @request.SdkUrlPatternError::InvalidRegexp => true
    _ => false
  }
  assert_true(list_syntax_error)
}

///|
test "SDK glob automaton crosses word boundaries and skips repeated atoms" {
  for n in [31, 32, 33, 63, 64, 65, 127, 128, 129, 1024] {
    let pattern = @request.UrlMatchPattern::from_text(
      "https://example.com/*Q" + "a*b*".repeat(n) + "Z",
    )
    assert_true(pattern.test_sdk_path("/prefixQZ"))
    assert_true(pattern.test_sdk_path("/Q" + "ab".repeat(n) + "Z"))
    assert_false(pattern.test_sdk_path("/Q" + "ab".repeat(n) + "cZ"))
  }
}

///|
test "SDK glob handles long anchored literals and ambiguous repetition without backtracking" {
  let a = "a".repeat(30000)
  let literal = @request.UrlMatchPattern::from_text("https://example.com/" + a)
  assert_true(literal.test_sdk_path("/" + a))
  assert_false(literal.test_sdk_path("/" + a + "c"))
  let multiple = @request.UrlMatchPattern::from_text(
    "https://example.com/*Q" + "a*b*".repeat(3000) + "Z",
  )
  assert_true(multiple.test_sdk_path("/QZ"))
  assert_true(multiple.test_sdk_path("/Q" + "ab".repeat(3000) + "Z"))
  assert_false(multiple.test_sdk_path("/Q" + "ab".repeat(3000) + "cZ"))
}

///|
test "SDK direct protocol host and port views" {
  let p = @request.UrlMatchPattern::from_text("https+https://*.example.com/*")
  assert_true(p.test_sdk_protocol("https"))
  assert_false(p.test_sdk_protocol("http"))
  assert_true(p.test_sdk_host("example.com"))
  assert_true(p.test_sdk_host("www.example.com"))
  assert_false(p.test_sdk_host("badexample.com"))
  assert_true(p.test_sdk_port(None, protocol="https"))
  assert_true(p.test_sdk_port(Some(""), protocol="https"))
  assert_true(p.test_sdk_port(Some("443"), protocol="https"))
  assert_false(p.test_sdk_port(Some("80"), protocol="https"))
  let legacy = @request.UrlMatchPattern::from_text("https://*.example.com/*")
  assert_false(legacy.test_port(Some(""), protocol="https"))
}

///|
test "SDK pattern view propagates through certificates and proxy bypass lists" {
  let cert_def : Json = { "id": "c", "matches": ["https://example.com/*a*b"] }
  let cert = @request.Certificate::new(cert_def)
  assert_true(cert.can_apply_to_sdk("https://example.com/xyzb"))
  assert_false(cert.can_apply_to("https://example.com/xyzb"))
  assert_false(cert.can_apply_to_sdk("http://example.com/xyzb"))
  let certs = @request.CertificateList::new(values=[cert_def])
  assert_true(certs.resolve_one_sdk("https://example.com/xyzb") is Some(_))
  let proxy_def : Json = {
    "id": "p",
    "host": "proxy.example",
    "match": "https://example.com/*",
    "bypass": ["https://example.com/*a*b"],
  }
  let proxy = @request.ProxyConfig::new(proxy_def)
  assert_false(proxy.matches_sdk_url("https://example.com/xyzb"))
  assert_true(proxy.matches_url("https://example.com/xyzb"))
  assert_true(proxy.matches_sdk_url("https://example.com/xyzc"))
  let proxies = @request.ProxyConfigList::new(values=[proxy_def])
  assert_true(proxies.resolve_sdk("https://example.com/xyzb") is None)
  assert_true(proxies.resolve_sdk("https://example.com/xyzc") is Some(_))
}
