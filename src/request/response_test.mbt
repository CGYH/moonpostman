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
