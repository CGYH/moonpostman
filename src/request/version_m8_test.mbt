// Pinned Postman Collection 5.3.1 and semver 7.7.1 fixtures.

///|
test "M8 semver safe-integer and length boundaries" {
  for
    (raw, exp) in [
      (
        "0.0.0", "{\"raw\":\"0.0.0\",\"major\":0,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"0.0.0\"}",
      ),
      (
        "v1.2.3", "{\"raw\":\"v1.2.3\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        " 1.2.3 ", "{\"raw\":\" 1.2.3 \",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "2147483647.0.0", "{\"raw\":\"2147483647.0.0\",\"major\":2147483647,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"2147483647.0.0\"}",
      ),
      (
        "2147483648.0.0", "{\"raw\":\"2147483648.0.0\",\"major\":2147483648,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"2147483648.0.0\"}",
      ),
      (
        "4294967295.0.0", "{\"raw\":\"4294967295.0.0\",\"major\":4294967295,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"4294967295.0.0\"}",
      ),
      (
        "4294967296.0.0", "{\"raw\":\"4294967296.0.0\",\"major\":4294967296,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"4294967296.0.0\"}",
      ),
      (
        "9007199254740991.0.0", "{\"raw\":\"9007199254740991.0.0\",\"major\":9007199254740991,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"9007199254740991.0.0\"}",
      ),
      ("9007199254740992.0.0", "{}"),
      (
        "1.2147483648.9007199254740991", "{\"raw\":\"1.2147483648.9007199254740991\",\"major\":1,\"minor\":2147483648,\"patch\":9007199254740991,\"prerelease\":[],\"build\":[],\"string\":\"1.2147483648.9007199254740991\"}",
      ),
      ("1.9007199254740992.0", "{}"),
      ("1.2.9007199254740992", "{}"),
      ("999999999999999999999999999999999999999999.1.0", "{}"),
      (
        "1.2.3-9007199254740991+0001", "{\"raw\":\"1.2.3-9007199254740991+0001\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":\"9007199254740991\",\"build\":\"0001\",\"string\":\"1.2.3-9007199254740991\"}",
      ),
      (
        "1.2.3-9007199254740992", "{\"raw\":\"1.2.3-9007199254740992\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":\"9007199254740992\",\"build\":[],\"string\":\"1.2.3-9007199254740992\"}",
      ),
      ("01.2.3", "{}"),
      ("1.2.3-01", "{}"),
      ("V1.2.3", "{}"),
      (
        "1.2.3-abc+xyz", "{\"raw\":\"1.2.3-abc+xyz\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":\"abc\",\"build\":\"xyz\",\"string\":\"1.2.3-abc\"}",
      ),
      ("1.2.3-", "{}"),
      ("1.2.3+", "{}"),
      (
        "  v1.2.3  ", "{\"raw\":\"  v1.2.3  \",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "1.2.3+xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
        "{\"raw\":\"1.2.3+xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":\"xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx\",\"string\":\"1.2.3\"}",
      ),
      (
        "1.2.3+xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx",
        "{}",
      ),
      (
        "                                                                                                                                                                                                                                                           1.2.3",
        "{\"raw\":\"                                                                                                                                                                                                                                                           1.2.3\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "                                                                                                                                                                                                                                                            1.2.3",
        "{}",
      ),
    ] {
    let expected = @json.parse(exp) catch { _ => abort("fixture") }
    let v = @request.Version::from_text(raw)
    assert_eq(v.to_json(), expected, msg=raw)
  }
}

///|
test "M8 strict SDK version objects, root metadata and child projections" {
  for
    (kind, raw, exp) in [
      (
        "version", "{\"major\":1,\"minor\":\"2\",\"patch\":3,\"version\":\"custom\",\"string\":\"legacy\",\"_x\":2,\"extra\":9}",
        "{\"major\":1,\"minor\":\"2\",\"patch\":3,\"string\":\"custom\"}",
      ),
      (
        "version", "{\"major\":null,\"prerelease\":[null,false,{}],\"build\":[]}",
        "{\"major\":null,\"prerelease\":\",false,[object Object]\",\"build\":[]}",
      ),
      (
        "version", "\"\u{feff}v1.2.3\u{feff}\"", "{\"raw\":\"\u{feff}v1.2.3\u{feff}\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "version", "\"\u{a0}1.2.3\u{a0}\"", "{\"raw\":\"\u{a0}1.2.3\u{a0}\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "version", "\"\u{2028}1.2.3\u{2029}\"", "{\"raw\":\"\u{2028}1.2.3\u{2029}\",\"major\":1,\"minor\":2,\"patch\":3,\"prerelease\":[],\"build\":[],\"string\":\"1.2.3\"}",
      ),
      (
        "collection", "{\"info\":{\"name\":\"\",\"_postman_id\":\"x\",\"_exporter_id\":\"a\",\"_foo\":1,\"x\":2,\"_\":{\"bad\":3}},\"_rootTag\":\"r\",\"_\":{\"tag\":1},\"x-meta\":[null,\"a\"]}",
        "{\"_\":{\"postman_id\":\"x\",\"exporter_id\":\"a\",\"foo\":1},\"item\":[],\"event\":[],\"variable\":[],\"info\":{\"_postman_id\":\"x\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"}}",
      ),
      (
        "collection", "{\"info\":{\"name\":\"X\",\"id\":\"explicit\",\"_postman_id\":\"other\",\"description\":{\"content\":\"d\",\"type\":\"text/plain\",\"x\":1},\"version\":{\"major\":1,\"minor\":\"2\",\"patch\":3,\"version\":\"custom\",\"string\":\"legacy\",\"_x\":2}},\"disabled\":0,\"auth\":null,\"protocolProfileBehavior\":{\"x\":1}}",
        "{\"_\":{\"postman_id\":\"other\"},\"disabled\":false,\"item\":[],\"event\":[],\"protocolProfileBehavior\":{\"x\":1},\"variable\":[],\"info\":{\"_postman_id\":\"explicit\",\"name\":\"X\",\"version\":{\"major\":1,\"minor\":\"2\",\"patch\":3,\"string\":\"custom\"},\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\",\"description\":{\"content\":\"d\",\"type\":\"text/plain\"}}}",
      ),
      (
        "collection", "{\"info\":{\"name\":false,\"_postman_id\":\"x\"}}", "{\"_\":{\"postman_id\":\"x\"},\"item\":[],\"event\":[],\"variable\":[],\"info\":{\"_postman_id\":\"x\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"}}",
      ),
      (
        "collection", "{\"info\":{\"name\":42,\"_postman_id\":\"x\"}}", "{\"_\":{\"postman_id\":\"x\"},\"item\":[],\"event\":[],\"variable\":[],\"info\":{\"_postman_id\":\"x\",\"name\":42,\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"}}",
      ),
      (
        "collection", "{\"id\":\"root\",\"name\":\"R\",\"_root\":1,\"description\":5,\"item\":[]}",
        "{\"_\":{\"root\":1},\"item\":[],\"event\":[],\"variable\":[],\"info\":{\"_postman_id\":\"root\",\"name\":\"R\",\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\",\"description\":{\"content\":5,\"type\":\"text/plain\"}}}",
      ),
      (
        "collection", "{\"info\":{\"name\":\"root\",\"_postman_id\":\"c\",\"version\":\"9007199254740991.0.0\"},\"item\":[{\"id\":\"g\",\"name\":\"group\",\"_x\":1,\"item\":[{\"id\":\"i\",\"_y\":2,\"request\":{\"method\":\"GET\",\"url\":\"https://example.test/a\",\"x\":1},\"response\":[{\"id\":\"r\",\"code\":200,\"body\":\"ok\",\"_preview\":\"x\",\"extra\":1}],\"extra\":1}],\"extra\":1}],\"extra\":1}",
        "{\"_\":{\"postman_id\":\"c\"},\"item\":[{\"_\":{\"x\":1},\"id\":\"g\",\"name\":\"group\",\"item\":[{\"_\":{\"y\":2},\"id\":\"i\",\"request\":{\"url\":{\"protocol\":\"https\",\"path\":[\"a\"],\"host\":[\"example\",\"test\"],\"query\":[],\"variable\":[]},\"method\":\"GET\"},\"response\":[{\"_\":{\"preview\":\"x\"},\"id\":\"r\",\"status\":\"OK\",\"code\":200,\"header\":[],\"body\":\"ok\",\"cookie\":[]}],\"event\":[]}],\"event\":[]}],\"event\":[],\"variable\":[],\"info\":{\"_postman_id\":\"c\",\"name\":\"root\",\"version\":{\"raw\":\"9007199254740991.0.0\",\"major\":9007199254740991,\"minor\":0,\"patch\":0,\"prerelease\":[],\"build\":[],\"string\":\"9007199254740991.0.0\"},\"schema\":\"https://schema.getpostman.com/json/collection/v2.1.0/collection.json\"}}",
      ),
    ] {
    let d = @json.parse(raw) catch { _ => abort("fixture") }
    let expected = @json.parse(exp) catch { _ => abort("fixture") }
    let actual = if kind == "version" {
      @request.Version::new(d).to_sdk_json()
    } else {
      @request.Collection::new(d).to_sdk_json()
    }
    assert_eq(actual, expected, msg=raw)
  }
}

///|
test "M8 safe integer accessors never wrap, reset clears wider components" {
  let version = @request.Version::from_text("2147483648.9007199254740991.2")
  assert_eq(version.major(), None)
  assert_eq(version.minor(), None)
  assert_eq(version.patch(), Some(2))
  assert_eq(version.major_int64(), Some(2147483648L))
  assert_eq(version.minor_int64(), Some(9007199254740991L))
  assert_eq(version.patch_int64(), Some(2L))
  version.set(Json::string("1.2.3"))
  assert_eq(version.major_int64(), Some(1L))
  version.set(Json::string("9007199254740992.0.0"))
  assert_eq(version.major_int64(), None)
  assert_eq(version.to_sdk_json(), Json::object({}))
}

///|
test "M8 document root extensions, explicit nulls and exact version survive separate SDK export" {
  let raw = "{\"info\":{\"name\":\"\",\"_postman_id\":\"c\",\"_exporter_id\":42,\"_\":{\"source\":true},\"description\":null,\"version\":null,\"x-info\":1},\"_rootTag\":\"r\",\"_\":{\"tag\":1},\"x-root\":[1,null],\"item\":[],\"auth\":null}"
  let d = @json.parse(raw) catch { _ => abort("fixture") }
  let c = @request.Collection::new(d)
  let doc = c.to_document_json()
  let info = @property.json_object_get(doc, "info").unwrap()
  assert_eq(@property.json_object_get(info, "name"), Some(Json::string("")))
  assert_eq(@property.json_object_get(info, "description"), Some(Json::null()))
  assert_eq(@property.json_object_get(info, "version"), Some(Json::null()))
  assert_eq(@property.json_object_get(info, "x-info"), Some(Json::number(1)))
  assert_eq(@property.json_object_get(doc, "_rootTag"), Some(Json::string("r")))
  assert_eq(
    @property.json_object_get(doc, "x-root"),
    Some(Json::array([Json::number(1), Json::null()])),
  )
  assert_eq(@request.Collection::new(doc).to_document_json(), doc)
  let sdk = c.to_sdk_json()
  let sdk_info = @property.json_object_get(sdk, "info").unwrap()
  assert_eq(@property.json_object_get(sdk_info, "name"), None)
  assert_eq(@property.json_object_get(sdk_info, "x-info"), None)
  assert_eq(@property.json_object_get(sdk, "x-root"), None)
  assert_eq(
    @property.json_object_get(sdk, "_"),
    Some(
      Json::object({
        "postman_id": Json::string("c"),
        "exporter_id": Json::number(42),
      }),
    ),
  )
}
