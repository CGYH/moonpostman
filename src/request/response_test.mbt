///|
fn buffer_json(bytes : Array[Int32]) -> Json {
  Json::object({
    "type": Json::string("Buffer"),
    "data": Json::array(bytes.map(fn(byte) { Json::number(byte.to_double()) })),
  })
}

///|
fn response_json_field(value : Json, key : String) -> Json? {
  match value {
    Json::Object(fields) => fields.get(key)
    _ => None
  }
}

///|
test "response reasons details and typed headers cookies" {
  let response = @request.Response::new(
    Json::object({
      "code": Json::number(200),
      "body": Json::string("random"),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("application/JSON"),
        }),
      ]),
      "cookie": Json::array([
        Json::object({
          "key": Json::string("session"),
          "value": Json::string("value"),
        }),
      ]),
    }),
  )
  assert_eq(response.code(), Some(200))
  assert_eq(response.reason(), Some("OK"))
  assert_eq(response.headers().get("content-type"), Some("application/JSON"))
  assert_eq(response.cookies().count(), 1)
  assert_eq(
    response_json_field(response.details(), "name"),
    Some(Json::string("OK")),
  )
  let gone = @request.Response::new(Json::object({ "code": Json::number(410) }))
  assert_eq(gone.reason(), Some("Gone"))
  let updated = @request.Response::new(
    Json::object({ "code": Json::number(200) }),
  )
  updated.update(Json::object({ "code": Json::number(201) }))
  assert_eq(updated.reason(), Some("Created"))
}

///|
test "response normalizes buffer json base64 and round trips stream" {
  let bytes = [80, 111, 115, 116, 109, 97, 110]
  let buffer = @request.Response::new(
    Json::object({ "stream": buffer_json(bytes) }),
  )
  assert_eq(buffer.text(), Some("Postman"))
  assert_eq(buffer.stream_json(), Some(buffer_json(bytes)))
  assert_eq(buffer.size().body, 7)
  let base64 = @request.Response::new(
    Json::object({
      "stream": Json::object({
        "type": Json::string("Base64"),
        "data": Json::string(@request.base64_encode(bytes)),
      }),
    }),
  )
  assert_eq(base64.text(), Some("Postman"))
  assert_eq(base64.stream_json(), Some(buffer_json(bytes)))
  let reconstructed = @request.Response::new(base64.to_json())
  assert_eq(reconstructed.text(), Some("Postman"))
}

///|
test "response parses json bom jsonp and arrays without executing code" {
  assert_eq(
    @request.Response::new(
      Json::object({ "body": Json::string("{ \"hello\": \"world\" }") }),
    ).json(),
    Json::object({ "hello": Json::string("world") }),
  )
  let bom = "\uFEFF{ \"hello\": \"world\" }"
  assert_eq(
    @request.Response::new(Json::object({ "body": Json::string(bom) })).json(),
    Json::object({ "hello": Json::string("world") }),
  )
  let jsonp = @request.Response::new(
    Json::object({ "body": Json::string("/**/callback({\"hello\":\"world\"})") }),
  )
  assert_eq(jsonp.jsonp(), Json::object({ "hello": Json::string("world") }))
  let plain = @request.Response::new(
    Json::object({ "body": Json::string("{\"hello\":\"world\"}") }),
  )
  assert_eq(plain.jsonp(), Json::object({ "hello": Json::string("world") }))
  let array = @request.Response::new(
    Json::object({ "body": Json::string("callback([{\"hello\":\"world\"}])") }),
  )
  assert_eq(
    array.jsonp(),
    Json::array([Json::object({ "hello": Json::string("world") })]),
  )
}

///|
test "response size priorities and data uri" {
  let empty = @request.Response::new(Json::object({}))
  assert_eq(empty.size().body, 0)
  assert_eq(empty.size().header, 32)
  assert_eq(empty.size().total, 32)
  assert_eq(empty.data_uri(), "data:text/plain;base64, ")
  let body = @request.Response::new(
    Json::object({ "body": Json::string("random") }),
  )
  assert_eq(body.size().body, 6)
  assert_eq(body.size().header, 32)
  assert_eq(body.data_uri(), "data:text/plain;base64, cmFuZG9t")
  let header = @request.Response::new(
    Json::object({
      "body": Json::string("random body longer than ten"),
      "header": Json::string("Content-Encoding: gzip\nContent-Length: 10"),
    }),
  )
  assert_eq(header.size().body, 10)
  let downloaded = @request.Response::new(
    Json::object({
      "body": Json::string("random"),
      "downloadedBytes": Json::number(6),
      "header": Json::string("Content-Length: 20"),
    }),
  )
  assert_eq(downloaded.size().body, 6)
  let json = @request.Response::new(
    Json::object({
      "body": Json::string("{\"foo\":\"bar\"}"),
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("application/json"),
        }),
      ]),
    }),
  )
  assert_eq(
    json.data_uri(),
    "data:application/json;base64, eyJmb28iOiJiYXIifQ==",
  )
}

///|
test "response encoding detects header and gzip magic" {
  let blank = @request.Response::new(Json::object({}))
  assert_eq(blank.encoding(), (None, None))
  let header = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Encoding"),
          "value": Json::string("arbitrary value"),
        }),
      ]),
    }),
  )
  assert_eq(header.encoding(), (Some("arbitrary value"), Some("header")))
  let gzip = @request.Response::new(
    Json::object({ "stream": buffer_json([31, 139, 8]) }),
  )
  assert_eq(gzip.encoding(), (Some("gzip"), Some("body")))
}

///|
test "response content info headers disposition and sniffing" {
  let plain = @request.Response::new(Json::object({}))
  let plain_info = plain.content_info()
  assert_eq(plain_info.mime_type, Some("text"))
  assert_eq(plain_info.mime_format, Some("plain"))
  assert_eq(plain_info.file_extension, Some("txt"))
  assert_eq(plain_info.file_name, Some("response.txt"))
  let json = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("application/json"),
        }),
        Json::object({
          "key": Json::string("content-disposition"),
          "value": Json::string("attachment; filename=test.Response.json"),
        }),
      ]),
    }),
  )
  let info = json.content_info()
  assert_eq(info.content_type, Some("application/json"))
  assert_eq(info.mime_type, Some("text"))
  assert_eq(info.mime_format, Some("json"))
  assert_eq(info.file_extension, Some("json"))
  assert_eq(info.file_name, Some("test.Response.json"))
  let encoded = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Disposition"),
          "value": Json::string(
            "attachment;filename*=utf-8''%E5%93%8D%E5%BA%94.json; filename = response.json",
          ),
        }),
      ]),
    }),
  )
  assert_eq(encoded.content_info().file_name, Some("响应.json"))
  let png = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
    }),
  )
  assert_eq(png.content_info().content_type, Some("image/png"))
  assert_eq(png.content_info().file_name, Some("response.png"))
}

///|
test "response content info unusual mime and malformed dispositions" {
  let script = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("application/x-ecmascript"),
        }),
      ]),
    }),
  )
  assert_eq(script.content_info().mime_type, Some("text"))
  assert_eq(script.content_info().mime_format, Some("script"))
  assert_eq(script.content_info().file_name, Some("response"))
  let xml = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string(
            "application/vnd.yamaha.openscoreformat.osfpvg+xml",
          ),
        }),
      ]),
    }),
  )
  assert_eq(xml.content_info().mime_format, Some("xml"))
  assert_eq(xml.content_info().file_extension, Some("osfpvg"))
  let unknown = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("machine/samaritan"),
        }),
      ]),
    }),
  )
  assert_eq(unknown.content_info().mime_type, Some("unknown"))
  assert_eq(unknown.content_info().mime_format, Some("raw"))
  let malformed = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("application/json"),
        }),
        Json::object({
          "key": Json::string("content-disposition"),
          "value": Json::string("form-data; filename;=\"bad.json\""),
        }),
      ]),
    }),
  )
  assert_eq(malformed.content_info().file_name, Some("response.json"))
}

///|
test "response content disposition edge cases and jpeg sniffing" {
  for
    item in [
      ("form-data; filename=\"test Response.json\"", "test Response.json"),
      ("attachment; filename=\"test\\\"Response.json\"", "test\"Response.json"),
      ("form-data; filename = test  Response.json", "test"),
      (
        "attachment; filename=testResponse.json; filename=test.json", "testResponse.json",
      ),
      ("form-data filename=\"testResponse.json\"", "response.json"),
      ("form-data; filename;=\"bad.json\"", "response.json"),
      ("filename = test.json; form-data", "response.json"),
      (
        "attachment;filename*=invalid-charset''%E5%93%8D%E5%BA%94.json", "response.json",
      ),
      ("attachment;filename*=iso-8859-1''myResponse.json", "myResponse.json"),
      ("attachment; filename=.response", ".response"),
      ("attachment; filename=testResponse", "testResponse"),
    ] {
    let (disposition, expected) = item
    let response = @request.Response::new(
      Json::object({
        "header": Json::array([
          Json::object({
            "key": Json::string("content-type"),
            "value": Json::string("application/json"),
          }),
          Json::object({
            "key": Json::string("content-disposition"),
            "value": Json::string(disposition),
          }),
        ]),
      }),
    )
    assert_eq(
      response.content_info().file_name,
      Some(expected),
      msg=disposition,
    )
  }
  let empty_disposition = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("content-type"),
          "value": Json::string("application/json"),
        }),
        Json::object({
          "key": Json::string("content-disposition"),
          "value": Json::string(""),
        }),
      ]),
    }),
  )
  assert_eq(empty_disposition.content_info().file_name, Some("response.json"))
  let jpeg = @request.Response::new(
    Json::object({ "stream": buffer_json([0xFF, 0xD8, 0xFF, 0x62]) }),
  )
  assert_eq(jpeg.content_info().content_type, Some("image/jpeg"))
  assert_eq(jpeg.content_info().file_name, Some("response.jpg"))
}

///|
test "response fixture header size and timing without secure connect" {
  let raw_header = "Content-Encoding: gzip\nContent-Length: 10"
  let body = "gzipped content xyzxyzxyzxyzxyzxyz"
  let response = @request.Response::new(
    Json::object({
      "code": Json::number(200),
      "body": Json::string(body),
      "header": Json::string(raw_header),
    }),
  )
  let size = response.size()
  assert_eq(size.body, 10)
  assert_eq(
    size.header,
    response.headers().content_size() +
    "HTTP/X.X 200 OK\r\n\r\n".length().to_int(),
  )
  assert_eq(size.total, size.body + size.header)
  let timings = Json::object({
    "offset": Json::object({
      "request": Json::number(42),
      "socket": Json::number(60.32290899999998),
      "lookup": Json::number(886.8630629999998),
      "connect": Json::number(1124.8914719999998),
      "response": Json::number(1840.1438239999998),
      "end": Json::number(1845.5300419999999),
      "done": Json::number(1864),
    }),
  })
  let phases = @request.Response::timing_phases(timings).unwrap()
  assert_eq(
    response_json_field(phases, "wait"),
    Some(Json::number(18.32290899999998)),
  )
  assert_eq(
    response_json_field(phases, "dns"),
    Some(Json::number(826.5401539999998)),
  )
  assert_eq(response_json_field(phases, "tcp"), Some(Json::number(238.028409)))
  assert_eq(
    response_json_field(phases, "firstByte"),
    Some(Json::number(715.252352)),
  )
  assert_eq(
    response_json_field(phases, "download"),
    Some(Json::number(5.386218000000099)),
  )
  assert_eq(
    response_json_field(phases, "process"),
    Some(Json::number(18.469958000000133)),
  )
  assert_eq(response_json_field(phases, "total"), Some(Json::number(1864)))
}

///|
test "response size js numeric strings and timing missing semantics" {
  let negative = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Length"),
          "value": Json::string("-2"),
        }),
      ]),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(negative.size().body, -2)
  assert_eq(negative.size().header, 52)
  assert_eq(negative.size().total, 50)
  let invalid = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Length"),
          "value": Json::string("x"),
        }),
      ]),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(invalid.size().body, 3)
  let decimal = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Length"),
          "value": Json::string("3.5"),
        }),
      ]),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(decimal.size().body, 3)
  let string_size = @request.Response::new(
    Json::object({
      "downloadedBytes": Json::string("4"),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(
    response_json_field(string_size.size_json(), "body"),
    Some(Json::string("4")),
  )
  assert_eq(
    response_json_field(string_size.size_json(), "total"),
    Some(Json::string("432")),
  )
  let empty_offset = @request.Response::timing_phases(
    Json::object({ "offset": Json::object({}) }),
  ).unwrap()
  assert_eq(response_json_field(empty_offset, "prepare"), None)
  assert_eq(response_json_field(empty_offset, "total"), None)
  assert_eq(response_json_field(empty_offset, "wait"), Some(Json::null()))
  let partial = @request.Response::timing_phases(
    Json::object({
      "offset": Json::object({
        "request": Json::number(1),
        "socket": Json::number(3),
        "response": Json::number(21),
      }),
    }),
  ).unwrap()
  assert_eq(response_json_field(partial, "prepare"), Some(Json::number(1)))
  assert_eq(response_json_field(partial, "wait"), Some(Json::number(2)))
  assert_eq(response_json_field(partial, "dns"), Some(Json::null()))
  assert_eq(response_json_field(partial, "firstByte"), Some(Json::null()))
  assert_eq(response_json_field(partial, "total"), None)
  let secure_zero = @request.Response::timing_phases(
    Json::object({
      "offset": Json::object({
        "request": Json::number(1),
        "socket": Json::number(3),
        "lookup": Json::number(5),
        "connect": Json::number(8),
        "secureConnect": Json::number(0),
        "response": Json::number(21),
        "end": Json::number(34),
        "done": Json::number(36),
      }),
    }),
  ).unwrap()
  assert_eq(
    response_json_field(secure_zero, "firstByte"),
    Some(Json::number(13)),
  )
  assert_eq(response_json_field(secure_zero, "secureHandshake"), None)
}

///|
test "response encoding precedence empty header and body gzip detection" {
  let blank = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Encoding"),
          "value": Json::string(""),
        }),
      ]),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(blank.encoding(), (None, None))
  let body_gzip = @request.Response::new(
    Json::object({ "body": Json::string("\u{001F}\u{008B}\u{0008}rest") }),
  )
  assert_eq(body_gzip.encoding(), (Some("gzip"), Some("body")))
  let empty_header_gzip = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Encoding"),
          "value": Json::string(""),
        }),
      ]),
      "body": Json::string("\u{001F}\u{008B}\u{0008}rest"),
    }),
  )
  assert_eq(empty_header_gzip.encoding(), (Some("gzip"), Some("body")))
  let deflate_header = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Encoding"),
          "value": Json::string("deflate"),
        }),
      ]),
      "body": Json::string("abc"),
    }),
  )
  assert_eq(
    deflate_header.encoding(),
    (Some("deflate"), Some("header")),
    msg="deflate header source",
  )
  let no_header = @request.Response::new(
    Json::object({ "body": Json::string("abc") }),
  )
  assert_eq(no_header.encoding(), (None, None), msg="no deflate body detection")
  let gzip_header_body = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Encoding"),
          "value": Json::string("gzip"),
        }),
      ]),
      "body": Json::string("\u{001F}\u{008B}\u{0008}rest"),
    }),
  )
  assert_eq(gzip_header_body.encoding(), (Some("gzip"), Some("header")))
  let stream = @request.Response::new_with_stream(
    Json::object({ "body": Json::string("ignored") }),
    @request.ResponseStreamInput::Buffer([0xFF, 0xFE]),
  )
  assert_eq(stream.data_uri(), "data:text/plain;base64, //4=")
  let empty_stream = @request.Response::new_with_stream(
    Json::object({}),
    @request.ResponseStreamInput::Buffer([]),
  )
  assert_eq(empty_stream.data_uri(), "data:text/plain;base64, ")
  let body_unicode = @request.Response::new(
    Json::object({ "body": Json::string("你") }),
  )
  assert_eq(body_unicode.data_uri(), "data:text/plain;base64, 5L2g")
}

///|
test "response original request is preserved and reason updates explicitly" {
  let original = Json::object({
    "url": Json::object({
      "protocol": Json::string("https"),
      "path": Json::array([Json::string("get")]),
      "host": Json::array([Json::string("postman-echo"), Json::string("com")]),
      "query": Json::array([]),
      "variable": Json::array([]),
    }),
    "method": Json::string("GET"),
  })
  let response = @request.Response::new(
    Json::object({
      "name": Json::string("sample"),
      "originalRequest": original,
      "code": Json::number(200),
      "body": Json::object({ "foo": Json::string("bar") }),
    }),
  )
  assert_eq(response.original_request_json(), Some(original))
  assert_eq(response.original_request().unwrap().http_method(), "GET")
  assert_eq(
    response.original_request().unwrap().url().to_string(),
    "https://postman-echo.com/get",
  )
  assert_eq(response.body(), Some(Json::object({ "foo": Json::string("bar") })))
  assert_eq(response.text(), Some("[object Object]"))
  match response.to_json() {
    Json::Object(fields) => {
      assert_eq(fields.get("originalRequest"), Some(original))
      assert_eq(fields.get("status"), Some(Json::string("OK")))
      assert_false(fields.contains("_details"))
    }
    _ => abort("response must serialize to an object")
  }
  response.update(
    Json::object({ "code": Json::number(201), "reason": Json::boolean(true) }),
  )
  assert_eq(response.reason(), Some("Created"))
  assert_eq(
    response_json_field(response.details(), "standardName"),
    Some(Json::string("Created")),
  )
}

///|
test "response timing phases with and without secure connect" {
  let timings = Json::object({
    "start": Json::number(1550571957689),
    "offset": Json::object({
      "request": Json::number(42),
      "socket": Json::number(60.32290899999998),
      "lookup": Json::number(886.8630629999998),
      "connect": Json::number(1124.8914719999998),
      "secureConnect": Json::number(1581.137341),
      "response": Json::number(1840.1438239999998),
      "end": Json::number(1845.5300419999999),
      "done": Json::number(1864),
    }),
  })
  let phases = @request.Response::timing_phases(timings).unwrap()
  assert_eq(response_json_field(phases, "prepare"), Some(Json::number(42)))
  assert_eq(response_json_field(phases, "total"), Some(Json::number(1864)))
  assert_eq(
    response_json_field(phases, "secureHandshake"),
    Some(Json::number(456.2458690000003)),
  )
  assert_eq(
    response_json_field(phases, "firstByte"),
    Some(Json::number(259.00648299999966)),
  )
  assert_eq(@request.Response::timing_phases(Json::object({})), None)
}

///|
test "response from node record maps inputs and keeps raw body bytes" {
  let record = @request.NodeResponse::new(
    status_code=203,
    status_message="local",
    headers=Json::object({ "x": Json::string("a") }),
    elapsed_time=Json::number(4),
    body=[0x6f, 0x6b],
    cookies=[
      Json::object({ "key": Json::string("sid"), "value": Json::string("s1") }),
    ],
  )
  let response = @request.Response::from_node(record)
  assert_eq(response.code(), Some(203))
  assert_eq(response.reason(), Some("local"))
  assert_eq(response.body(), Some(Json::string("ok")))
  assert_eq(response.text(), Some("ok"))
  assert_eq(response.stream_bytes(), Some([0x6f, 0x6b]))
  assert_eq(response.headers().get("x"), Some("a"))
  assert_eq(response.cookies().count(), 1)
  let sdk = response.to_sdk_json()
  assert_eq(response_json_field(sdk, "code"), Some(Json::number(203)))
  assert_eq(response_json_field(sdk, "status"), Some(Json::string("local")))
  assert_eq(response_json_field(sdk, "responseTime"), Some(Json::number(4)))
  assert_eq(response_json_field(sdk, "responseSize"), Some(Json::number(2)))
  assert_eq(response_json_field(sdk, "stream"), Some(buffer_json([0x6f, 0x6b])))
  assert_false(sdk.stringify().contains("_details"))
  assert_true(
    match response_json_field(sdk, "id") {
      Some(Json::String(value)) => value.length() > 0
      _ => false
    },
  )
  response.update(
    Json::object({
      "code": Json::number(201),
      "header": Json::array([
        Json::object({ "key": Json::string("x"), "value": Json::string("b") }),
      ]),
    }),
  )
  assert_eq(response.code(), Some(201))
  assert_eq(response.reason(), Some("Created"))
  assert_eq(response.body(), Some(Json::string("ok")))
  assert_eq(response.text(), Some("ok"))
  assert_eq(response.stream_bytes(), Some([0x6f, 0x6b]))
  assert_eq(response.headers().get("x"), Some("b"))
  assert_eq(response.cookies().count(), 0)
  assert_eq(
    response_json_field(response.to_sdk_json(), "responseTime"),
    Some(Json::number(4)),
  )
  assert_eq(
    response_json_field(response.to_sdk_json(), "responseSize"),
    Some(Json::number(2)),
  )
  let reread = @request.Response::new(response.to_sdk_json())
  assert_eq(reread.to_sdk_json(), response.to_sdk_json())
}

///|
test "response partial update preserves omitted values and rebuilds lists" {
  let response = @request.Response::new(
    Json::object({
      "code": Json::number(200),
      "header": Json::array([
        Json::object({ "key": Json::string("x"), "value": Json::string("a") }),
      ]),
      "cookie": Json::array([
        Json::object({ "key": Json::string("c"), "value": Json::string("v") }),
      ]),
      "body": Json::string("original"),
      "stream": buffer_json([0x53, 0x54, 0x52]),
      "responseTime": Json::number(7),
      "downloadedBytes": Json::number(5),
      "originalRequest": Json::object({
        "url": Json::string("https://api.example.com/base?x=1"),
        "method": Json::string("GET"),
      }),
    }),
  )
  response.update(Json::object({ "code": Json::number(201) }))
  assert_eq(response.code(), Some(201))
  assert_eq(response.reason(), Some("Created"))
  assert_eq(response.body(), Some(Json::string("original")))
  assert_eq(response.text(), Some("STR"))
  assert_eq(response.stream_bytes(), Some([0x53, 0x54, 0x52]))
  assert_eq(response.headers().count(), 0)
  assert_eq(response.cookies().count(), 0)
  assert_eq(
    response_json_field(response.to_sdk_json(), "responseTime"),
    Some(Json::number(7)),
  )
  assert_eq(
    response_json_field(response.to_sdk_json(), "downloadedBytes"),
    Some(Json::number(5)),
  )
  assert_eq(
    response_json_field(response.to_sdk_json(), "responseSize"),
    Some(Json::number(3)),
  )
  assert_eq(
    response.original_request().unwrap().url().to_string(),
    "https://api.example.com/base?x=1",
  )
  response.update(Json::object({}))
  assert_eq(response.code(), Some(201))
  assert_eq(response.reason(), Some("Created"))
  assert_eq(response.body(), Some(Json::string("original")))
  assert_eq(response.stream_bytes(), Some([0x53, 0x54, 0x52]))
  assert_eq(response.original_request().unwrap().http_method(), "GET")
  response.update(Json::object({ "code": Json::null() }))
  assert_eq(response.code(), None)
  assert_eq(response.reason(), Some("Created"))
  assert_eq(
    response_json_field(response.to_sdk_json(), "code"),
    Some(Json::null()),
  )
  assert_eq(
    response_json_field(response.to_document_json(), "code"),
    Some(Json::null()),
  )
  response.update(Json::object({ "body": Json::null() }))
  assert_eq(response.body(), Some(Json::null()))
  assert_eq(response.stream_bytes(), Some([0x53, 0x54, 0x52]))
  response.update(Json::object({ "stream": Json::string("raw-string") }))
  assert_eq(response.stream_json(), Some(Json::string("raw-string")))
  assert_eq(response.text(), Some("raw-string"))
  response.update(
    Json::object({
      "responseTime": Json::null(),
      "downloadedBytes": Json::null(),
    }),
  )
  assert_eq(
    response_json_field(response.to_sdk_json(), "responseTime"),
    Some(Json::null()),
  )
  assert_eq(
    response_json_field(response.to_sdk_json(), "downloadedBytes"),
    Some(Json::null()),
  )
  assert_eq(
    response_json_field(response.to_document_json(), "downloadedBytes"),
    Some(Json::null()),
  )
  response.update(Json::object({ "originalRequest": Json::null() }))
  assert_eq(response.original_request().unwrap().http_method(), "GET")
  response.update(
    Json::object({
      "originalRequest": Json::object({
        "url": Json::string("https://example.com/new?z=2"),
        "method": Json::string("POST"),
      }),
    }),
  )
  assert_eq(response.original_request().unwrap().http_method(), "POST")
  assert_eq(
    response.original_request().unwrap().url().to_string(),
    "https://example.com/new?z=2",
  )
}

///|
test "response input contracts keep body text and stream bytes separate" {
  let text = @request.Response::new(
    Json::object({ "body": Json::string("text") }),
  )
  assert_eq(text.body(), Some(Json::string("text")))
  assert_eq(text.stream_bytes(), None)
  assert_eq(text.text(), Some("text"))
  let body_buffer = @request.Response::new(
    Json::object({ "body": buffer_json([0x00, 0x2c, 0xff]) }),
  )
  assert_eq(body_buffer.body(), Some(buffer_json([0x00, 0x2c, 0xff])))
  assert_eq(body_buffer.stream_json(), Some(buffer_json([0x00, 0x2c, 0xff])))
  let stream_json = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x50, 0x6f, 0x73, 0x74, 0x6d, 0x61, 0x6e]),
    }),
  )
  assert_eq(
    stream_json.stream_bytes(),
    Some([0x50, 0x6f, 0x73, 0x74, 0x6d, 0x61, 0x6e]),
  )
  assert_eq(stream_json.text(), Some("Postman"))
  let base64 = @request.Response::new(
    Json::object({
      "stream": Json::object({
        "type": Json::string("Base64"),
        "data": Json::string("UG9zdG1hbg=="),
      }),
    }),
  )
  assert_eq(
    base64.stream_bytes(),
    Some([0x50, 0x6f, 0x73, 0x74, 0x6d, 0x61, 0x6e]),
  )
  assert_eq(base64.text(), Some("Postman"))
  let empty = @request.Response::new(
    Json::object({ "stream": buffer_json([]) }),
  )
  assert_eq(empty.stream_bytes(), Some([]))
  assert_eq(empty.text(), Some(""))
  assert_eq(
    response_json_field(empty.to_sdk_json(), "responseSize"),
    Some(Json::number(0)),
  )
  let nul = @request.Response::new(
    Json::object({ "stream": buffer_json([0x00, 0x41]) }),
  )
  assert_eq(nul.stream_bytes(), Some([0x00, 0x41]))
  let invalid = @request.Response::new(
    Json::object({ "stream": buffer_json([0xff]) }),
  )
  assert_eq(invalid.stream_bytes(), Some([0xff]))
  assert_eq(invalid.text(), Some("\u{FFFD}"))
  let non_ascii = @request.Response::new(
    Json::object({ "stream": buffer_json([0xE4, 0xBD, 0xA0]) }),
  )
  assert_eq(non_ascii.text(), Some("你"))
  let both = @request.Response::new(
    Json::object({
      "body": Json::string("text-only"),
      "stream": buffer_json([0x73, 0x74, 0x72, 0x65, 0x61, 0x6d]),
    }),
  )
  assert_eq(both.body(), Some(Json::string("text-only")))
  assert_eq(both.text(), Some("stream"))
  let object_body = @request.Response::new(
    Json::object({ "body": Json::object({ "foo": Json::string("bar") }) }),
  )
  assert_eq(
    response_json_field(object_body.to_sdk_json(), "stream"),
    Some(Json::object({ "foo": Json::string("bar") })),
  )
  let object_with_stream = @request.Response::new(
    Json::object({
      "body": Json::object({ "a": Json::number(1) }),
      "stream": buffer_json([0x01]),
    }),
  )
  assert_eq(
    response_json_field(object_with_stream.to_sdk_json(), "stream"),
    Some(Json::object({ "a": Json::number(1) })),
  )
  assert_eq(
    response_json_field(object_with_stream.to_sdk_json(), "responseSize"),
    Some(Json::number(1)),
  )
  let array_buffer = @request.Response::new_with_stream(
    Json::object({ "body": Json::string("ignored") }),
    @request.ResponseStreamInput::ArrayBuffer([0x01, 0x02]),
  )
  assert_eq(array_buffer.stream_bytes(), Some([0x01, 0x02]))
  assert_eq(array_buffer.text(), Some("\u{0001}\u{0002}"))
  assert_eq(
    response_json_field(array_buffer.to_sdk_json(), "stream"),
    Some(Json::object({})),
  )
  assert_eq(
    response_json_field(array_buffer.to_sdk_json(), "responseSize"),
    Some(Json::number(2)),
  )
  let empty_headers = @request.Response::new(
    Json::object({ "header": Json::array([]) }),
  )
  let null_headers = @request.Response::new(
    Json::object({ "header": Json::null() }),
  )
  assert_eq(
    response_json_field(empty_headers.to_sdk_json(), "header"),
    Some(Json::array([])),
  )
  assert_eq(
    response_json_field(null_headers.to_sdk_json(), "header"),
    Some(Json::array([])),
  )
  assert_eq(
    response_json_field(null_headers.to_document_json(), "header"),
    Some(Json::null()),
  )
}

///|
test "response sdk export omits extensions while document export preserves them" {
  let response = @request.Response::new(
    Json::object({
      "id": Json::string("r"),
      "timings": Json::object({
        "offset": Json::object({ "end": Json::number(1) }),
      }),
      "_postman_previewlanguage": Json::string("json"),
      "header": Json::null(),
    }),
  )
  let sdk = response.to_sdk_json()
  assert_false(sdk.stringify().contains("timings"))
  assert_false(sdk.stringify().contains("_details"))
  assert_eq(
    response_json_field(sdk, "_"),
    Some(Json::object({ "postman_previewlanguage": Json::string("json") })),
  )
  let document = response.to_document_json()
  assert_eq(
    response_json_field(document, "_postman_previewlanguage"),
    Some(Json::string("json")),
  )
  assert_true(response_json_field(document, "timings") is Some(_))
  assert_eq(response_json_field(document, "header"), Some(Json::null()))
}

///|
test "response reason and detail table matches the fixed upstream codes" {
  assert_eq(
    @request.Response::new(Json::object({ "code": Json::number(207) })).reason(),
    Some("Multi-Status (WebDAV) (RFC 4918)"),
  )
  assert_eq(
    @request.Response::new(Json::object({ "code": Json::number(418) })).reason(),
    Some("I'm a teapot (RFC 2324)"),
  )
  let unknown = @request.Response::new(
    Json::object({ "code": Json::number(451) }),
  )
  assert_eq(unknown.reason(), None)
  let unknown_details = unknown.details()
  assert_eq(response_json_field(unknown_details, "name"), None)
  assert_eq(response_json_field(unknown_details, "standardName"), None)
  assert_eq(
    response_json_field(unknown_details, "code"),
    Some(Json::number(451)),
  )
  let known = @request.Response::new(
    Json::object({ "code": Json::number(599) }),
  )
  assert_eq(known.reason(), Some("Network connect timeout error[23]"))
  assert_eq(
    response_json_field(known.details(), "standardName"),
    Some(Json::string("Network connect timeout error[23]")),
  )
}

///|
test "response text decodes declared stream charsets and BOM" {
  let sjis = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x93, 0xFA, 0x96, 0x7B, 0x8C, 0xEA]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=Shift_JIS"),
        }),
      ]),
    }),
  )
  assert_eq(sjis.content_info().charset, Some("shift_jis"))
  assert_eq(sjis.text(), Some("日本語"))
  let win = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xCF, 0xF0, 0xE8, 0xE2, 0xE5, 0xF2]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; foo=bar; charset=\"WINDOWS-1251\""),
        }),
      ]),
    }),
  )
  assert_eq(win.content_info().charset, Some("windows-1251"))
  assert_eq(win.text(), Some("Привет"))
  let utf8_bom = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xEF, 0xBB, 0xBF, 0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf-8"),
        }),
      ]),
    }),
  )
  assert_eq(utf8_bom.text(), Some("a"))
  let utf16 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xFF, 0xFE, 0x61, 0x00]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf-16le"),
        }),
      ]),
    }),
  )
  assert_eq(utf16.text(), Some("a"))
  let utf16_declared_utf8 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xFF, 0xFE, 0x61, 0x00]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf-8"),
        }),
      ]),
    }),
  )
  assert_eq(utf16_declared_utf8.text(), Some("\u{FFFD}\u{FFFD}a\u{0}"))
  let unknown = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xE9]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=foo"),
        }),
      ]),
    }),
  )
  assert_eq(unknown.text(), Some("\u{FFFD}"))
  let latin1 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xE9]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=iso-8859-1"),
        }),
      ]),
    }),
  )
  assert_eq(latin1.text(), Some("é"))
  let array_buffer = @request.Response::new_with_stream(
    Json::object({}),
    @request.ResponseStreamInput::ArrayBuffer([0xEF, 0xBB, 0xBF, 0x61]),
  )
  assert_eq(array_buffer.text(), Some("\u{00EF}\u{00BB}\u{00BF}a"))
  let body_only = @request.Response::new(
    Json::object({
      "body": Json::string("hé"),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=windows-1251"),
        }),
      ]),
    }),
  )
  assert_eq(body_only.text(), Some("hé"))
  let content_encoding = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xE0, 0xA4, 0x41]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string(
            "text/plain; charset=utf-8; Content-Encoding: gzip",
          ),
        }),
      ]),
    }),
  )
  assert_eq(content_encoding.text(), Some("\u{FFFD}A"))
  let base64 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=base64"),
        }),
      ]),
    }),
  )
  assert_eq(base64.text(), Some("YQ=="))
  let hex = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=hex"),
        }),
      ]),
    }),
  )
  assert_eq(hex.text(), Some("61"))
  let numeric = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xCF, 0xF0, 0xE8, 0xE2, 0xE5, 0xF2]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=1251"),
        }),
      ]),
    }),
  )
  assert_eq(numeric.text(), Some("Привет"))
  let latin_control = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x80, 0x9F]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=iso-8859-1"),
        }),
      ]),
    }),
  )
  assert_eq(latin_control.text(), Some("\u{0080}\u{009F}"))
  let ascii = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x80, 0x41]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=us-ascii"),
        }),
      ]),
    }),
  )
  assert_eq(ascii.text(), Some("\u{FFFD}A"))
  let cp1252 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x80]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=cp1252"),
        }),
      ]),
    }),
  )
  assert_eq(cp1252.text(), Some("€"))
}

///|
test "response text covers legacy SBCS aliases and utf16/utf32 auto" {
  let cp437 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x82]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=437"),
        }),
      ]),
    }),
  )
  assert_eq(cp437.text(), Some("é"))
  let cp932 = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x93, 0xFA]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=cp932"),
        }),
      ]),
    }),
  )
  assert_eq(cp932.text(), Some("日"))
  let utf16_auto_be = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x00, 0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf16"),
        }),
      ]),
    }),
  )
  assert_eq(utf16_auto_be.text(), Some("a"))
  let utf16_auto_bom = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xFF, 0xFE, 0x61, 0x00]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf16"),
        }),
      ]),
    }),
  )
  assert_eq(utf16_auto_bom.text(), Some("a"))
  let utf32_le = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x61, 0x00, 0x00, 0x00]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf32le"),
        }),
      ]),
    }),
  )
  assert_eq(utf32_le.text(), Some("a"))
  let utf32_be = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x00, 0x00, 0x00, 0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf32be"),
        }),
      ]),
    }),
  )
  assert_eq(utf32_be.text(), Some("a"))
  let utf32_auto = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x00, 0x00, 0x00, 0x61]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf32"),
        }),
      ]),
    }),
  )
  assert_eq(utf32_auto.text(), Some("a"))
  let utf32_auto_bom = @request.Response::new(
    Json::object({
      "stream": buffer_json([0xFF, 0xFE, 0x00, 0x00, 0x61, 0x00, 0x00, 0x00]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf32"),
        }),
      ]),
    }),
  )
  assert_eq(utf32_auto_bom.text(), Some("a"))
}

///|
test "response text decodes utf7 and utf7 imap" {
  let utf7 = @request.Response::new(
    Json::object({
      "stream": buffer_json([
        0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x20, 0x2B, 0x2D, 0x20, 0x57, 0x6F, 0x72, 0x6C,
        0x64,
      ]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf7"),
        }),
      ]),
    }),
  )
  assert_eq(utf7.text(), Some("Hello + World"))
  let utf7_euro = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x2B, 0x49, 0x4B, 0x77, 0x2D]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf7"),
        }),
      ]),
    }),
  )
  assert_eq(utf7_euro.text(), Some("€"))
  let imap = @request.Response::new(
    Json::object({
      "stream": buffer_json([
        0x48, 0x65, 0x6C, 0x6C, 0x6F, 0x20, 0x26, 0x2D, 0x20, 0x57, 0x6F, 0x72, 0x6C,
        0x64,
      ]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf7imap"),
        }),
      ]),
    }),
  )
  assert_eq(imap.text(), Some("Hello & World"))
  let imap_euro = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x26, 0x49, 0x4B, 0x77, 0x2D]),
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("text/plain; charset=utf7imap"),
        }),
      ]),
    }),
  )
  assert_eq(imap_euro.text(), Some("€"))
}

///|
test "response json bom comments errors and jsonp matrix" {
  let object = @request.Response::new(
    Json::object({ "body": Json::string("{ \"hello\": \"world\" }") }),
  )
  assert_eq(object.json(), Json::object({ "hello": Json::string("world") }))
  let array = @request.Response::new(
    Json::object({ "body": Json::string("[1,2]") }),
  )
  assert_eq(array.json(), Json::array([Json::number(1), Json::number(2)]))
  let scalar = @request.Response::new(
    Json::object({ "body": Json::string("null") }),
  )
  assert_eq(scalar.json(), Json::null())
  for
    bom in [
      "\u{FEFF}", "\u{BBBF}", "\u{00FF}\u{00FE}", "\u{00EF}\u{00BB}\u{00BF}",
    ] {
    let response = @request.Response::new(
      Json::object({ "body": Json::string(bom + "{\"a\":1}") }),
    )
    assert_eq(response.json(), Json::object({ "a": Json::number(1) }))
    let message = try {
      ignore(response.json(strict=true))
      ""
    } catch {
      @request.ResponseJsonError::JsonError(value) => value
      _ => ""
    }
    assert_true(message.contains("byte order mark"), msg="BOM strict")
  }
  for text in ["/*x*/{\"a\":1}", "//x\n{\"a\":1}", "{\"a\":1,}", "[1,]"] {
    let response = @request.Response::new(
      Json::object({ "body": Json::string(text) }),
    )
    let message = try {
      ignore(response.json())
      ""
    } catch {
      @request.ResponseJsonError::JsonError(value) => value
      _ => ""
    }
    assert_true(message.length() > 0, msg="comments/trailing comma rejected")
  }
  let malformed = @request.Response::new(
    Json::object({ "body": Json::string("{ \"hello: \"world\" }") }),
  )
  let message = try {
    ignore(malformed.json())
    ""
  } catch {
    @request.ResponseJsonError::JsonError(value) => value
    _ => ""
  }
  assert_true(message.contains("line 1"), msg="error line")
  assert_true(message.contains("column 12"), msg="error column")
  assert_true(message.contains("{ \"hello: \"world\" }"), msg="error context")
  assert_true(message.contains("^"), msg="error caret")
  let multiline = @request.Response::new(
    Json::object({ "body": Json::string("{\n  \"a\": 1,\n  \"b\": [\n}") }),
  )
  let multiline_message = try {
    ignore(multiline.json())
    ""
  } catch {
    @request.ResponseJsonError::JsonError(value) => value
    _ => ""
  }
  assert_true(multiline_message.contains("line 4"), msg="multiline error line")
  let duplicate = @request.Response::new(
    Json::object({ "body": Json::string("{\"a\":1,\"a\":2}") }),
  )
  assert_eq(duplicate.json(), Json::object({ "a": Json::number(2) }))
  let plain_jsonp = @request.Response::new(
    Json::object({ "body": Json::string("{\"a\":1}") }),
  )
  assert_eq(plain_jsonp.jsonp(), Json::object({ "a": Json::number(1) }))
  for
    text in [
      "cb({\"a\":1});", "/*x*/cb({\"a\":1});", "cb({\"a\":1});;", "window.cb({\"a\":1});",
      "cb({\"a\":1}",
    ] {
    let response = @request.Response::new(
      Json::object({ "body": Json::string(text) }),
    )
    assert_eq(
      response.jsonp(),
      Json::object({ "a": Json::number(1) }),
      msg=text,
    )
  }
  let bad_line_comment = @request.Response::new(
    Json::object({ "body": Json::string("//x\ncb({\"a\":1});") }),
  )
  let line_comment_message = try {
    ignore(bad_line_comment.jsonp())
    ""
  } catch {
    @request.ResponseJsonError::JsonError(value) => value
    _ => ""
  }
  assert_true(line_comment_message.length() > 0, msg="line comment rejected")
  let nested_paren = @request.Response::new(
    Json::object({ "body": Json::string("cb({\"a\":\"x)y\"});") }),
  )
  let nested_message = try {
    ignore(nested_paren.jsonp())
    ""
  } catch {
    @request.ResponseJsonError::JsonError(value) => value
    _ => ""
  }
  assert_true(nested_message.length() > 0, msg="nested paren strip bug")
}

///|
test "response json reviver order deletion null and root" {
  let response = @request.Response::new(
    Json::object({ "body": Json::string("{\"a\":1,\"b\":2,\"c\":null}") }),
  )
  let keys : Array[String] = []
  let result = response.json_with_reviver(fn(key, value) {
    keys.push(key)
    match (key, value) {
      ("a", Json::Number(_, ..)) => Some(Json::number(11))
      ("b", _) => None
      _ => Some(value)
    }
  })
  assert_eq(
    result,
    Some(Json::object({ "a": Json::number(11), "c": Json::null() })),
  )
  assert_eq(keys, ["a", "b", "c", ""], msg="post-order keys and root last")
  assert_eq(keys.length(), 4, msg="object reviver call count")
  assert_true(keys.contains("a"), msg="child key visited")
  assert_true(keys.contains("b"), msg="deleted child visited")
  assert_eq(
    response.json(),
    Json::object({
      "a": Json::number(1),
      "b": Json::number(2),
      "c": Json::null(),
    }),
    msg="original response unchanged",
  )
  let array = @request.Response::new(
    Json::object({ "body": Json::string("[1,2]") }),
  )
  let array_keys : Array[String] = []
  let array_result = array.json_with_reviver(fn(key, value) {
    array_keys.push(key)
    match (key, value) {
      ("0", Json::Number(_, ..)) => Some(Json::number(11))
      ("1", _) => None
      _ => Some(value)
    }
  })
  assert_eq(
    array_result,
    Some(Json::array([Json::number(11), Json::null()])),
    msg="array deletion becomes null",
  )
  assert_eq(array_keys, ["0", "1", ""], msg="array reviver positions and root")
  assert_eq(array_keys.length(), 3, msg="array reviver call count")
  let root = response.json_with_reviver(fn(key, value) {
    if key == "" {
      None
    } else {
      Some(value)
    }
  })
  assert_eq(root, None, msg="root deletion")
  let jsonp_response = @request.Response::new(
    Json::object({ "body": Json::string("cb({\"a\":1,\"b\":2})") }),
  )
  let jsonp_keys : Array[String] = []
  let jsonp_result = jsonp_response.jsonp_with_reviver(fn(key, value) {
    jsonp_keys.push(key)
    match (key, value) {
      ("a", Json::Number(_, ..)) => Some(Json::number(11))
      ("b", _) => None
      _ => Some(value)
    }
  })
  assert_eq(jsonp_result, Some(Json::object({ "a": Json::number(11) })))
  assert_eq(jsonp_keys, ["a", "b", ""], msg="jsonp reviver order")
  let bom_jsonp = @request.Response::new(
    Json::object({ "body": Json::string("\u{FEFF}cb({\"a\":1});") }),
  )
  assert_eq(
    bom_jsonp.jsonp(strict=true),
    Json::object({ "a": Json::number(1) }),
    msg="jsonp wrapper strips BOM before strict parse",
  )
}

///|
test "response content info covers mime table unknown rules and signatures" {
  let pdf = @request.Response::new(
    Json::object({
      "stream": buffer_json([0x25, 0x50, 0x44, 0x46, 0x2D, 0x31, 0x2E, 0x34]),
    }),
  )
  assert_eq(pdf.content_info().content_type, Some("application/pdf"))
  assert_eq(pdf.content_info().mime_type, Some("embed"))
  assert_eq(pdf.content_info().mime_format, Some("pdf"))
  assert_eq(pdf.content_info().file_extension, Some("pdf"))
  assert_eq(pdf.content_info().file_name, Some("response.pdf"))
  let vendor = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("application/vnd.api+json"),
        }),
      ]),
    }),
  )
  assert_eq(vendor.content_info().mime_type, Some("text"))
  assert_eq(vendor.content_info().mime_format, Some("json"))
  assert_eq(vendor.content_info().file_extension, None)
  assert_eq(vendor.content_info().file_name, Some("response"))
  let unknown = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("foo/bar"),
        }),
      ]),
    }),
  )
  assert_eq(unknown.content_info().mime_type, Some("unknown"))
  assert_eq(unknown.content_info().mime_format, Some("raw"))
  let normalized = @request.Response::new(
    Json::object({
      "header": Json::array([
        Json::object({
          "key": Json::string("Content-Type"),
          "value": Json::string("application/json ; charset = utf-8"),
        }),
      ]),
    }),
  )
  assert_eq(normalized.content_info().content_type, Some("application/json"))
  assert_eq(normalized.content_info().charset, Some("utf8"))
  assert_eq(normalized.content_info().file_name, Some("response.json"))
}

///|
test "response text covers multibyte family boundaries" {
  let cases : Array[(String, Array[Int32], String)] = [
    ("gbk", [214, 208, 206, 196], "中文"),
    ("big5", [164, 164, 164, 229], "中文"),
    ("euc-kr", [199, 209, 177, 219], "한글"),
    ("euc-jp", [198, 252, 203, 220, 184, 236], "日本語"),
    ("gb18030", [214, 208, 206, 196], "中文"),
    ("shift_jis", [147, 250, 150, 123, 140, 234], "日本語"),
    ("gbk", [214], "\u{FFFD}"),
    ("big5", [164], "\u{FFFD}"),
    ("euc-kr", [199], "\u{FFFD}"),
    ("euc-jp", [198], "\u{FFFD}"),
    ("gb18030", [214], "\u{FFFD}"),
    ("shift_jis", [147], "\u{FFFD}"),
    ("gbk", [214, 48, 65], "\u{FFFD}0A"),
    ("gbk", [214, 208, 129], "中\u{FFFD}"),
    ("big5", [164, 48, 65], "\u{FFFD}0A"),
    ("big5", [164, 164, 164], "中\u{FFFD}"),
    ("euc-kr", [199, 48, 65], "\u{FFFD}0A"),
    ("euc-kr", [199, 209, 199], "한\u{FFFD}"),
    ("euc-jp", [198, 48, 65], "\u{FFFD}0A"),
    ("euc-jp", [198, 252, 198], "日\u{FFFD}"),
    ("shift_jis", [147, 48, 65], "\u{FFFD}0A"),
    ("shift_jis", [147, 250, 147], "日\u{FFFD}"),
    ("gb18030", [214, 48, 65], "\u{FFFD}0A"),
    ("gb18030", [214, 208, 129], "中\u{FFFD}"),
  ]
  for case in cases {
    let response = @request.Response::new(
      Json::object({
        "stream": buffer_json(case.1),
        "header": Json::array([
          Json::object({
            "key": Json::string("Content-Type"),
            "value": Json::string("text/plain; charset=" + case.0),
          }),
        ]),
      }),
    )
    assert_eq(response.text(), Some(case.2), msg=case.0)
  }
}
