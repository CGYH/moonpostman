///|
pub struct ResponseSize {
  body : Int32
  header : Int32
  total : Int32
}

///|
pub struct ResponseContentInfo {
  charset : String?
  content_type : String?
  file_extension : String?
  mime_format : String?
  mime_type : String?
  file_name : String?
}

///|
pub struct Response {
  property : @property.Property
  mut status_value : String?
  mut code_value : Int32?
  mut headers_value : HeaderList
  mut header_null : Bool
  mut cookies_value : CookieList
  mut body_value : Json?
  mut stream_value : Array[Int32]?
  mut original_request_value : Request?
  mut response_time_value : Json?
  mut response_size_value : Int32?
  mut downloaded_bytes_value : Int32?
}

///|
pub fn Response::new(definition : Json) -> Response {
  let response = {
    property: @property.Property::new(Some(definition)),
    status_value: None,
    code_value: None,
    headers_value: HeaderList::new(),
    header_null: false,
    cookies_value: CookieList::new(),
    body_value: None,
    stream_value: None,
    original_request_value: None,
    response_time_value: None,
    response_size_value: None,
    downloaded_bytes_value: None,
  }
  ensure_generated_id(response.property)
  response.update(definition)
  response
}

///|
pub fn Response::update(self : Response, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      self.code_value = match members.get("code") {
        Some(Json::Number(value, ..)) => Some(value.to_int())
        Some(Json::String(text)) => Some(decimal_int(text))
        _ => None
      }
      let reason = match members.get("reason") {
        Some(Json::String(text)) => Some(text)
        _ =>
          match members.get("status") {
            Some(Json::String(text)) => Some(text)
            _ => None
          }
      }
      self.status_value = match reason {
        Some(text) => Some(text)
        None => http_reason(self.code_value)
      }
      self.original_request_value = match members.get("originalRequest") {
        Some(value) if @property.json_truthy(value) => {
          let request = Request::new(value)
          @property.PropertyOwner::owner_set_parent(request, Some(self))
          Some(request)
        }
        _ => None
      }
      self.body_value = members.get("body")
      self.response_time_value = members.get("responseTime")
      self.downloaded_bytes_value = match members.get("downloadedBytes") {
        Some(Json::Number(value, ..)) => Some(value.to_int())
        _ => None
      }
      self.header_null = members.get("header") == Some(Json::null())
      self.headers_value = match members.get("header") {
        Some(Json::String(text)) => HeaderList::parse(text, parent=self)
        Some(Json::Array(values)) => HeaderList::from_json(values, parent=self)
        Some(Json::Object(values)) =>
          HeaderList::from_object(values, parent=self)
        _ => HeaderList::new(parent=self)
      }
      self.cookies_value = match members.get("cookie") {
        Some(Json::Array(values)) => CookieList::new(parent=self, values~)
        _ => CookieList::new(parent=self)
      }
      self.stream_value = match members.get("body") {
        Some(Json::Object(_)) =>
          Some(
            utf8_bytes_of(
              @variable.js_string(members.get("body").unwrap_or(Json::null())),
            ),
          )
        _ => normalize_stream(members.get("stream"))
      }
      self.response_size_value = self.stream_value.map(fn(bytes) {
        bytes.length()
      })
    }
    _ => ()
  }
}

///|
fn decimal_int(text : String) -> Int32 {
  let mut value = 0
  for ch in text {
    if ch < '0' || ch > '9' {
      return value
    }
    value = value * 10 + (ch.to_int() - 48)
  }
  value
}

///|
fn normalize_stream(value : Json?) -> Array[Int32]? {
  match value {
    Some(Json::Object(fields)) => {
      let kind = match fields.get("type") {
        Some(Json::String(text)) => text
        _ => ""
      }
      match (kind, fields.get("data")) {
        ("Buffer", Some(Json::Array(values))) => {
          let bytes : Array[Int32] = []
          for value in values {
            match value {
              Json::Number(byte, ..) => bytes.push(byte.to_int())
              _ => ()
            }
          }
          Some(bytes)
        }
        ("Base64", Some(Json::String(text))) => base64_decode(text)
        _ => None
      }
    }
    _ => None
  }
}

///|
fn http_reason(code : Int32?) -> String? {
  match code {
    Some(100) => Some("Continue")
    Some(101) => Some("Switching Protocols")
    Some(200) => Some("OK")
    Some(201) => Some("Created")
    Some(202) => Some("Accepted")
    Some(203) => Some("Non-Authoritative Information")
    Some(204) => Some("No Content")
    Some(205) => Some("Reset Content")
    Some(206) => Some("Partial Content")
    Some(300) => Some("Multiple Choices")
    Some(301) => Some("Moved Permanently")
    Some(302) => Some("Found")
    Some(303) => Some("See Other")
    Some(304) => Some("Not Modified")
    Some(307) => Some("Temporary Redirect")
    Some(308) => Some("Permanent Redirect")
    Some(400) => Some("Bad Request")
    Some(401) => Some("Unauthorized")
    Some(402) => Some("Payment Required")
    Some(403) => Some("Forbidden")
    Some(404) => Some("Not Found")
    Some(405) => Some("Method Not Allowed")
    Some(406) => Some("Not Acceptable")
    Some(407) => Some("Proxy Authentication Required")
    Some(408) => Some("Request Timeout")
    Some(409) => Some("Conflict")
    Some(410) => Some("Gone")
    Some(411) => Some("Length Required")
    Some(412) => Some("Precondition Failed")
    Some(413) => Some("Payload Too Large")
    Some(414) => Some("URI Too Long")
    Some(415) => Some("Unsupported Media Type")
    Some(416) => Some("Range Not Satisfiable")
    Some(417) => Some("Expectation Failed")
    Some(418) => Some("I'm a Teapot")
    Some(422) => Some("Unprocessable Entity")
    Some(429) => Some("Too Many Requests")
    Some(500) => Some("Internal Server Error")
    Some(501) => Some("Not Implemented")
    Some(502) => Some("Bad Gateway")
    Some(503) => Some("Service Unavailable")
    Some(504) => Some("Gateway Timeout")
    Some(505) => Some("HTTP Version Not Supported")
    _ => None
  }
}

///|
pub fn Response::reason(self : Response) -> String? {
  match self.status_value {
    Some(value) => Some(value)
    None => http_reason(self.code_value)
  }
}

///|
pub fn Response::details(self : Response) -> Json {
  Json::object({
    "name": self.reason().map(Json::string).unwrap_or(Json::null()),
    "standardName": http_reason(self.code_value)
    .map(Json::string)
    .unwrap_or(Json::null()),
    "detail": Json::string(http_detail(self.code_value)),
    "code": self.code_value
    .map(fn(code) { Json::number(code.to_double()) })
    .unwrap_or(Json::null()),
  })
}

///|
fn http_detail(code : Int32?) -> String {
  match code {
    Some(200) => "The request has succeeded."
    Some(201) =>
      "The request has been fulfilled and resulted in a new resource being created."
    Some(204) =>
      "The server successfully processed the request and is not returning any content."
    Some(400) =>
      "The server could not understand the request due to invalid syntax."
    Some(401) => "The request requires user authentication."
    Some(403) =>
      "The server understood the request, but is refusing to fulfill it."
    Some(404) => "The server has not found anything matching the Request-URI."
    Some(410) =>
      "The requested resource is no longer available at the server and no forwarding address is known."
    Some(500) =>
      "The server encountered an unexpected condition which prevented it from fulfilling the request."
    _ => ""
  }
}

///|
pub fn Response::text(self : Response) -> String? {
  match self.stream_value {
    Some(bytes) =>
      match decode_utf8(bytes) {
        Some(text) => Some(text)
        None => self.body_text()
      }
    None => self.body_text()
  }
}

///|
fn Response::body_text(self : Response) -> String? {
  match self.body_value {
    Some(Json::String(text)) => Some(text)
    Some(value) => Some(@variable.js_string(value))
    None => None
  }
}

///|
pub fn Response::json(self : Response, strict~ : Bool = false) -> Json raise {
  let text = self.text().unwrap_or("")
  let normalized = if strict { text } else { strip_bom_and_json_comments(text) }
  @json.parse(normalized)
}

///|
fn strip_bom_and_json_comments(text : String) -> String {
  let mut start = 0
  if text.length() > 0 && text.get(0) == Some(0xFEFF) {
    start = 1
  }
  let mut index = start
  while index + 1 < text.length() &&
        text.get(index) == Some(0x2F) &&
        text.get(index + 1) == Some(0x2A) {
    index += 2
    while index + 1 < text.length() &&
          !(text.get(index) == Some(0x2A) && text.get(index + 1) == Some(0x2F)) {
      index += 1
    }
    if index + 1 < text.length() {
      index += 2
    }
  }
  text[index:].to_owned()
}

///|
pub fn Response::jsonp(self : Response, strict~ : Bool = false) -> Json raise {
  let text = strip_bom_and_json_comments(self.text().unwrap_or(""))
  let left = text.find("(")
  let right = last_response_paren(text)
  let json = match (left, right) {
    (Some(start), Some(end)) if end > start => text[start + 1:end].to_owned()
    _ => text
  }
  if strict {
    @json.parse(json)
  } else {
    @json.parse(strip_bom_and_json_comments(json))
  }
}

///|
fn last_response_paren(text : String) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(0x29) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
pub fn Response::size(self : Response) -> ResponseSize {
  let body = match self.downloaded_bytes_value {
    Some(value) => value
    None =>
      match self.headers_value.get("Content-Length") {
        Some(value) => decimal_int(value.trim().to_owned())
        None =>
          match self.stream_value {
            Some(bytes) => bytes.length()
            None => utf8_length(self.body_text().unwrap_or(""))
          }
      }
  }
  let reason = self.reason().unwrap_or("undefined")
  let header = ("HTTP/X.X " +
    self.code_value.map(fn(v) { v.to_string() }).unwrap_or("undefined") +
    " " +
    reason +
    "\r\n\r\n")
    .length()
    .to_int() +
    self.headers_value.content_size()
  { body, header, total: body + header, }
}

///|
fn utf8_length(text : String) -> Int32 {
  let mut result = 0
  for ch in text {
    let code = ch.to_int()
    result += if code <= 0x7F {
      1
    } else if code <= 0x7FF {
      2
    } else if code <= 0xFFFF {
      3
    } else {
      4
    }
  }
  result
}

///|
pub fn Response::data_uri(self : Response) -> String {
  match self.content_info().content_type {
    Some(content_type) => {
      let bytes = match self.stream_value {
        Some(bytes) => bytes
        None => utf8_bytes_of(self.body_text().unwrap_or(""))
      }
      "data:" + content_type + ";base64, " + base64_encode(bytes)
    }
    None => ""
  }
}

///|
fn utf8_bytes_of(text : String) -> Array[Int32] {
  let bytes : Array[Int32] = []
  for ch in text {
    for byte in utf8_char_bytes(ch.to_int()) {
      bytes.push(byte)
    }
  }
  bytes
}

///|
pub fn Response::encoding(self : Response) -> (String?, String?) {
  match self.headers_value.get("Content-Encoding") {
    Some(value) => (Some(value), Some("header"))
    None =>
      match self.stream_value {
        Some(bytes) if bytes.length() >= 3 &&
          bytes[0] == 0x1F &&
          bytes[1] == 0x8B &&
          bytes[2] == 0x08 => (Some("gzip"), Some("body"))
        _ => (None, None)
      }
  }
}

///|
pub fn Response::content_info(self : Response) -> ResponseContentInfo {
  let raw_type = self.headers_value.get("Content-Type")
  let detected = match raw_type {
    Some(value) if value.trim().length() > 0 => detect_mime(value)
    _ =>
      match self.stream_value {
        Some(bytes) => sniff_bytes(bytes)
        None => detect_mime("text/plain")
      }
  }
  let file_name = disposition_file_name(
    self.headers_value.get("Content-Disposition"),
  )
  let default_name = if file_name is None {
    match detected.2 {
      Some(ext) if ext.length() > 0 => Some("response." + ext)
      _ => Some("response")
    }
  } else {
    None
  }
  {
    charset: detected.0,
    content_type: detected.1,
    file_extension: detected.2,
    mime_format: detected.3,
    mime_type: detected.4,
    file_name: if file_name is Some(_) {
      file_name
    } else {
      default_name
    },
  }
}

///|
fn detect_mime(value : String) -> (String?, String?, String?, String?, String?) {
  let pieces = value.trim().to_owned().split(";").to_array()
  let source = pieces[0]
    .to_owned()
    .trim()
    .to_owned()
    .replace_all(old=" ", new="")
    .to_lower()
  let charset = match pieces.length() > 1 {
    true =>
      match
        pieces[1]
        .to_owned()
        .trim()
        .to_owned()
        .to_lower()
        .replace_all(old="charset=", new="") {
        "" => Some("utf8")
        text => Some(text)
      }
    false => Some("utf8")
  }
  let slash = source.find("/")
  match slash {
    None => (Some("utf8"), None, None, None, None)
    Some(index) => {
      let kind = source[:index].to_owned()
      let subtype = source[index + 1:].to_owned()
      let mime_type = if kind == "application" && subtype == "ogg" {
        Some("audio")
      } else if ["application", "text"].contains(kind) {
        if subtype.contains("json") ||
          subtype.contains("xml") ||
          subtype.contains("javascript") ||
          subtype.contains("ecmascript") ||
          subtype.contains("plain") ||
          kind == "text" {
          Some("text")
        } else {
          Some("unknown")
        }
      } else if ["image", "audio", "video", "font"].contains(kind) {
        Some(kind)
      } else {
        Some("unknown")
      }
      let format = if kind == "application" && subtype == "ogg" {
        Some("ogg")
      } else if subtype.contains("json") {
        Some("json")
      } else if subtype.contains("xml") {
        Some("xml")
      } else if subtype.contains("javascript") || subtype.contains("ecmascript") {
        Some("script")
      } else if kind == "image" || kind == "audio" || kind == "video" {
        Some(kind)
      } else if subtype == "plain" {
        Some("plain")
      } else {
        Some("raw")
      }
      let extension = if subtype.contains("hal") && subtype.contains("json") {
        None
      } else {
        mime_extension(source, subtype)
      }
      (charset, Some(source), extension, format, mime_type)
    }
  }
}

///|
fn mime_extension(source : String, subtype : String) -> String? {
  match source {
    "text/plain" => Some("txt")
    "application/json" => Some("json")
    "application/ogg" => Some("ogx")
    "image/jpeg" => Some("jpg")
    _ =>
      if subtype.contains("+") {
        let plus = last_subtype_plus(subtype)
        match plus {
          Some(index) => {
            let vendor = subtype[:index].to_owned()
            let dot = last_subtype_dot(vendor)
            match dot {
              Some(position) => Some(vendor[position + 1:].to_owned())
              None => Some(vendor)
            }
          }
          None => None
        }
      } else if [
          "png", "gif", "jpg", "jpeg", "bmp", "webp", "mp3", "mp4", "ogg", "xml",
          "html",
        ].contains(subtype) {
        Some(subtype)
      } else {
        None
      }
  }
}

///|
fn last_subtype_plus(text : String) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(0x2B) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
fn last_subtype_dot(text : String) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(0x2E) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
fn sniff_bytes(
  bytes : Array[Int32],
) -> (String?, String?, String?, String?, String?) {
  if bytes.length() >= 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47 {
    (Some("utf8"), Some("image/png"), Some("png"), Some("image"), Some("image"))
  } else if bytes.length() >= 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF {
    (
      Some("utf8"),
      Some("image/jpeg"),
      Some("jpg"),
      Some("image"),
      Some("image"),
    )
  } else if bytes.length() >= 6 &&
    bytes[0] == 0x47 &&
    bytes[1] == 0x49 &&
    bytes[2] == 0x46 {
    (Some("utf8"), Some("image/gif"), Some("gif"), Some("image"), Some("image"))
  } else if bytes.length() >= 3 &&
    bytes[0] == 0x49 &&
    bytes[1] == 0x44 &&
    bytes[2] == 0x33 {
    (
      Some("utf8"),
      Some("audio/mpeg"),
      Some("mp3"),
      Some("audio"),
      Some("audio"),
    )
  } else {
    detect_mime("text/plain")
  }
}

///|
fn disposition_file_name(value : String?) -> String? {
  match value {
    None => None
    Some(header) if header.trim().length() == 0 => None
    Some(header) => {
      let disposition_kind = header.split(";").to_array()[0]
        .to_owned()
        .trim()
        .to_owned()
        .to_lower()
      if !["attachment", "form-data", "inline"].contains(disposition_kind) {
        return None
      }
      let encoded = find_disposition_token(header, "filename*")
      match encoded {
        Some(token) =>
          match decode_extended_filename(token) {
            Some(name) => return Some(name)
            None => ()
          }
        None => ()
      }
      match find_disposition_token(header, "filename") {
        Some(token) => {
          let trimmed = token.trim().to_owned()
          if trimmed.has_prefix("\"") &&
            trimmed.has_suffix("\"") &&
            trimmed.length() >= 2 {
            Some(
              unescape_quoted_filename(
                trimmed[1:trimmed.length() - 1].to_owned(),
              ),
            )
          } else if trimmed.contains(" ") {
            Some(trimmed.split(" ").to_array()[0].to_owned())
          } else {
            Some(trimmed)
          }
        }
        None => None
      }
    }
  }
}

///|
fn unescape_quoted_filename(text : String) -> String {
  let builder = StringBuilder(capacity=text.length())
  let mut index = 0
  while index < text.length() {
    if text.get(index) == Some(0x5C) && index + 1 < text.length() {
      match text.get(index + 1) {
        Some(unit) => builder.write_char(Int32::unsafe_to_char(unit.to_int()))
        None => ()
      }
      index += 2
    } else {
      match text.get(index) {
        Some(unit) => builder.write_char(Int32::unsafe_to_char(unit.to_int()))
        None => ()
      }
      index += 1
    }
  }
  builder.to_string()
}

///|
fn find_disposition_token(header : String, wanted : String) -> String? {
  for part in header.split(";") {
    let token = part.to_owned().trim().to_owned()
    let equals = token.find("=")
    match equals {
      Some(index) => {
        let key = token[:index].to_owned().trim().to_owned().to_lower()
        if token[:index].to_owned().has_suffix(";") {
          continue
        }
        if key == wanted {
          return Some(token[index + 1:].to_owned().trim().to_owned())
        }
      }
      None => ()
    }
  }
  None
}

///|
fn decode_extended_filename(token : String) -> String? {
  let first = token.find("'")
  match first {
    None => None
    Some(index) => {
      let charset = token[:index].to_owned().to_lower()
      let rest = token[index + 1:].to_owned()
      let second = rest.find("'")
      match second {
        None => None
        Some(language_end) => {
          let encoded = rest[language_end + 1:].to_owned()
          if charset == "utf-8" {
            percent_decode(encoded)
          } else if charset == "iso-8859-1" {
            let decoded : Array[Int32] = []
            for ch in encoded {
              let code = ch.to_int()
              if (code > 0x7E && code < 0xA0) || code > 0xFF {
                decoded.push(0x3F)
              } else {
                decoded.push(code)
              }
            }
            decode_utf8(decoded)
          } else {
            None
          }
        }
      }
    }
  }
}

///|
pub fn Response::timing_phases(timings : Json) -> Json? {
  match timings {
    Json::Object(fields) =>
      match fields.get("offset") {
        Some(Json::Object(offset)) => {
          let request = number_field(offset, "request")
          let socket = number_field(offset, "socket")
          let lookup = number_field(offset, "lookup")
          let connect = number_field(offset, "connect")
          let response = number_field(offset, "response")
          let end = number_field(offset, "end")
          let done = number_field(offset, "done")
          let secure = match offset.get("secureConnect") {
            Some(Json::Number(value, ..)) => Some(value)
            _ => None
          }
          let result : Map[String, Json] = Map([])
          result.set("prepare", Json::number(request))
          result.set("wait", Json::number(socket - request))
          result.set("dns", Json::number(lookup - socket))
          result.set("tcp", Json::number(connect - lookup))
          match secure {
            Some(handshake) => {
              result.set("secureHandshake", Json::number(handshake - connect))
              result.set("firstByte", Json::number(response - handshake))
            }
            None => result.set("firstByte", Json::number(response - connect))
          }
          result.set("download", Json::number(end - response))
          result.set("process", Json::number(done - end))
          result.set("total", Json::number(done))
          Some(Json::object(result))
        }
        _ => None
      }
    _ => None
  }
}

///|
fn number_field(fields : Map[String, Json], key : String) -> Double {
  match fields.get(key) {
    Some(Json::Number(value, ..)) => value
    _ => 0.0
  }
}

///|
pub fn Response::code(self : Response) -> Int32? {
  self.code_value
}

///|
pub fn Response::headers(self : Response) -> HeaderList {
  self.headers_value
}

///|
pub fn Response::cookies(self : Response) -> CookieList {
  self.cookies_value
}

///|
pub fn Response::body(self : Response) -> Json? {
  self.body_value
}

///|
pub fn Response::original_request(self : Response) -> Request? {
  self.original_request_value
}

///|
pub fn Response::original_request_json(self : Response) -> Json? {
  self.original_request_value.map(fn(request) { request.to_json() })
}

///|
pub fn Response::stream_json(self : Response) -> Json? {
  self.stream_value.map(fn(bytes) {
    Json::object({
      "type": Json::string("Buffer"),
      "data": Json::array(bytes.map(fn(b) { Json::number(b.to_double()) })),
    })
  })
}

///|
pub fn Response::to_json(self : Response) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key == "_" {
          match value {
            Json::Object(meta) =>
              meta.each(fn(meta_key, meta_value) {
                if meta_key == "postman_previewlanguage" {
                  fields.set("_postman_previewlanguage", meta_value)
                }
              })
            _ => ()
          }
        } else if ![
            "_details", "status", "code", "header", "headers", "body", "stream",
            "cookie", "cookies", "originalRequest", "responseTime", "responseSize",
            "downloadedBytes",
          ].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.status_value {
    Some(value) => fields.set("status", Json::string(value))
    None => ()
  }
  match self.code_value {
    Some(value) => fields.set("code", Json::number(value.to_double()))
    None => ()
  }
  fields.set("header", self.headers_value.to_json())
  match self.body_value {
    Some(value) => fields.set("body", value)
    None => ()
  }
  match self.stream_json() {
    Some(value) => fields.set("stream", value)
    None => ()
  }
  fields.set("cookie", self.cookies_value.to_json())
  match self.original_request_json() {
    Some(value) => fields.set("originalRequest", value)
    None => ()
  }
  match self.response_time_value {
    Some(value) => fields.set("responseTime", value)
    None => ()
  }
  match self.response_size_value {
    Some(value) => fields.set("responseSize", Json::number(value.to_double()))
    None => ()
  }
  match self.downloaded_bytes_value {
    Some(value) =>
      fields.set("downloadedBytes", Json::number(value.to_double()))
    None => ()
  }
  Json::object(fields)
}

///|
pub fn Response::to_document_json(self : Response) -> Json {
  match (self.to_json(), self.header_null) {
    (Json::Object(fields), true) => {
      fields.set("header", Json::null())
      Json::object(fields)
    }
    _ => self.to_json()
  }
}

///|
pub impl @property.PropertyItem for Response with fn item_index_value(self, key) {
  match key {
    "id" => self.property.id()
    _ => None
  }
}

///|
pub impl @property.PropertyItem for Response with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Response with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Response with fn item_disabled(self) {
  self.property.is_disabled()
}

///|
pub impl @property.PropertyItem for Response with fn item_supports_update(_self) {
  true
}

///|
pub impl @property.PropertyItem for Response with fn item_update(self, source) {
  self.update(source.to_json())
}

///|
pub impl @property.PropertyOwner for Response with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Response with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Response with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Response with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Response with fn owner_lookup(self, key) {
  match key {
    "status" => self.status_value.map(Json::string)
    "code" => self.code_value.map(fn(value) { Json::number(value.to_double()) })
    "header" => Some(self.headers_value.to_json())
    "cookie" => Some(self.cookies_value.to_json())
    "body" => self.body_value
    "originalRequest" => self.original_request_json()
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Response with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Response with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Response with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}
