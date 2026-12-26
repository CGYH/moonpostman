///|
test "long glob literal and separated wildcard runs" {
  let a = "a".repeat(30000)
  let literal = @request.UrlMatchPattern::from_text("https://example.com/" + a)
  assert_true(literal.test_path("/" + a))
  assert_false(literal.test_path("/" + a + "b"))
  let stars = @request.UrlMatchPattern::from_text(
    "https://example.com/" + "*".repeat(30000) + "b",
  )
  assert_true(stars.test_path("/" + a + "b"))
  assert_false(stars.test_path("/" + a))
  let middle = @request.UrlMatchPattern::from_text(
    "https://example.com/*" + "a".repeat(15000) + "b*",
  )
  assert_true(middle.test_path("/" + a + "b/"))
  assert_false(middle.test_path("/" + a + "c/"))
}

///|
test "long URL preserves many replacement segments" {
  let raw = "https://example.com/" +
    "{{x/y}}/".repeat(20000) +
    "?" +
    "k={{x&y}}&".repeat(1000) +
    "#{{x#y}}"
  let url = @request.Url::from_text(raw)
  assert_eq(url.path().unwrap().length(), 20001)
  assert_eq(url.path().unwrap()[19999], "{{x/y}}")
  assert_eq(url.query().count(), 1001)
  assert_eq(url.hash(), Some("{{x#y}}"))
  assert_eq(url.to_string(), raw)
}

///|
// Reference recurrence retained only for short independent test inputs.
fn reference_glob(pattern : String, text : String) -> Bool {
  let n = text.length()
  let mut prev = Array::make(n + 1, false)
  prev[0] = true
  for i in 0..<pattern.length() {
    let curr = Array::make(n + 1, false)
    let star = pattern.get(i) == Some(0x2A)
    curr[0] = star && prev[0]
    for j in 1..<=n {
      curr[j] = if star {
        prev[j] || curr[j - 1]
      } else {
        prev[j - 1] &&
        (pattern.get(i) == Some(0x3F) || pattern.get(i) == text.get(j - 1))
      }
    }
    prev = curr
  }
  prev[n]
}

///|
fn short_strings(alphabet : Array[String], length : Int32) -> Array[String] {
  let mut layer = [""]
  let all = [""]
  for _ in 0..<length {
    let next : Array[String] = []
    for prefix in layer {
      for ch in alphabet {
        next.push(prefix + ch)
        all.push(prefix + ch)
      }
    }
    layer = next
  }
  all
}

///|
test "glob agrees with independent DP for exhaustive short cases" {
  let patterns = short_strings(["a", "b", "*", "?"], 5)
  let texts = short_strings(["a", "b", "/"], 4)
  for suffix in patterns {
    let pattern = @request.UrlMatchPattern::from_text(
      "https://example.com/" + suffix,
    )
    for text in texts {
      assert_eq(
        pattern.test_path("/" + text),
        reference_glob("/" + suffix, "/" + text),
      )
    }
  }
}

///|
test "glob question segment crosses word boundaries" {
  for n in [63, 64, 65, 127, 128, 129, 1024] {
    let segment = "a?".repeat(n) + "z"
    let pattern = @request.UrlMatchPattern::from_text(
      "https://example.com/*" + segment + "*",
    )
    let text = "ab".repeat(n)
    assert_true(pattern.test_path("/" + "c".repeat(40) + text + "z/suffix"))
    assert_false(pattern.test_path("/" + text + "y/suffix"))
  }
}

///|
test "URL restoration preserves variables across all components" {
  let raw = "https://{{user}}:{{pa:ss}}@{{host.name}}:{{port}}/{{a/b}}/:id?{{k&k}}={{v=v}}#{{h#h}}"
  let url = @request.Url::from_text(raw)
  assert_eq(url.to_string(), raw)
  assert_eq(url.host(), Some(["{{host.name}}"]))
  assert_eq(url.port(), Some(Json::string("{{port}}")))
  assert_eq(url.auth().unwrap().user, Some("{{user}}"))
  assert_eq(url.auth().unwrap().password, Some("{{pa:ss}}"))
  assert_eq(url.path(), Some(["{{a/b}}", ":id"]))
  assert_eq(url.hash(), Some("{{h#h}}"))
  assert_eq(url.query().all()[0].key(), Some("{{k&k}}"))
  assert_eq(url.query().all()[0].value(), Some(Json::string("{{v=v}}")))
}

///|
test "glob fixed SDK ordinary single-star path witnesses" {
  for
    (pattern, path, expected) in [
      ("/foo?bar*", "/fooabar/baz", true),
      ("/foo?bar*", "/foo/baz", false),
      ("/a*b", "/ab", true),
      ("/a*b", "/a/b", true),
      ("/a*b", "/axxc", false),
      ("/*a?b", "/xaab", true),
      ("/*a?b", "/xab", false),
      ("/*.json", "/x.json", true),
      ("/*.json", "/x-json", false),
      ("/a?b", "/a💩b", false),
      ("/a??b", "/a💩b", true),
    ] {
    assert_eq(
      @request.UrlMatchPattern::from_text("https://example.com" + pattern).test_path(
        path,
      ),
      expected,
    )
  }
}
