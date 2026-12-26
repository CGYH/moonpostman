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
/// A response body/stream as accepted by the fixed SDK. Buffer and ArrayBuffer
/// inputs keep their bytes; other JSON values (including object bodies) keep
/// their JSON shape, matching the reference `stream` property.
priv enum ResponseStreamState {
  StreamBuffer(Array[Int32])
  StreamArrayBuffer(Array[Int32])
  StreamJson(Json)
}

///|
/// A record for constructing a response from data already acquired by a caller.
/// `body` is the raw response bytes; status text, headers and elapsed time map
/// directly to the reference `createFromNode` inputs.
pub(all) struct NodeResponse {
  headers : Json?
  status_code : Int32?
  status_message : String?
  elapsed_time : Json?
  body : Array[Int32]?
  cookies : Array[Json]?
  id : String?
}

///|
pub fn NodeResponse::new(
  headers? : Json,
  status_code? : Int32,
  status_message? : String,
  elapsed_time? : Json,
  body? : Array[Int32],
  cookies? : Array[Json],
  id? : String,
) -> NodeResponse {
  { headers, status_code, status_message, elapsed_time, body, cookies, id, }
}

///|
/// The raw byte stream input for callers that hold bytes rather than JSON.
pub(all) enum ResponseStreamInput {
  Buffer(Array[Int32])
  ArrayBuffer(Array[Int32])
}

///|
pub struct Response {
  property : @property.Property
  mut status_value : String?
  priv mut details_name_value : String?
  mut code_value : Int32?
  priv mut code_null : Bool
  mut headers_value : HeaderList
  mut header_null : Bool
  mut cookies_value : CookieList
  mut body_value : Json?
  priv mut stream_state : ResponseStreamState?
  mut original_request_value : Request?
  mut response_time_value : Json?
  mut response_size_value : Int32?
  mut downloaded_bytes_value : Json?
}

///|
pub fn Response::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> Response {
  let response = {
    property: @property.Property::new(Some(definition)),
    status_value: None,
    details_name_value: None,
    code_value: None,
    code_null: false,
    headers_value: HeaderList::new(),
    header_null: false,
    cookies_value: CookieList::new(),
    body_value: None,
    stream_state: None,
    original_request_value: None,
    response_time_value: None,
    response_size_value: None,
    downloaded_bytes_value: None,
  }
  ensure_generated_id(response.property, id_source?)
  response.update(definition)
  response
}

///|
/// Builds a response from the already-acquired body, headers, status, elapsed
/// time and cookies. The body bytes are kept unchanged and the text body is
/// decoded with the same UTF-8 replacement semantics as Buffer.toString().
pub fn Response::from_node(record : NodeResponse) -> Response {
  let fields : Map[String, Json] = Map([])
  match record.status_code {
    Some(value) => fields.set("code", Json::number(value.to_double()))
    None => ()
  }
  match record.status_message {
    Some(value) => fields.set("status", Json::string(value))
    None => ()
  }
  match record.headers {
    Some(value) => fields.set("header", value)
    None => ()
  }
  match record.elapsed_time {
    Some(value) => fields.set("responseTime", value)
    None => ()
  }
  match record.cookies {
    Some(values) => fields.set("cookie", Json::array(values))
    None => ()
  }
  match record.id {
    Some(value) => fields.set("id", Json::string(value))
    None => ()
  }
  match record.body {
    Some(bytes) =>
      fields.set("body", Json::string(response_decode_utf8_lossy(bytes)))
    None => ()
  }
  let response = Response::new(Json::object(fields))
  match record.body {
    Some(bytes) => response.set_buffer_stream(bytes)
    None => ()
  }
  response
}

///|
/// Builds a response with a raw Buffer/ArrayBuffer stream. This covers inputs
/// that JSON cannot represent without losing the stream kind.
pub fn Response::new_with_stream(
  definition : Json,
  stream : ResponseStreamInput,
) -> Response {
  let response = Response::new(definition)
  let body_overrides = match definition {
    Json::Object(members) =>
      match members.get("body") {
        Some(value) => response_body_is_stream_object(value)
        None => false
      }
    _ => false
  }
  let length = match stream {
    Buffer(bytes) => bytes.length()
    ArrayBuffer(bytes) => bytes.length()
  }
  if !body_overrides {
    response.stream_state = Some(
      match stream {
        Buffer(bytes) => StreamBuffer(bytes)
        ArrayBuffer(bytes) => StreamArrayBuffer(bytes)
      },
    )
  }
  response.response_size_value = Some(length)
  response
}

///|
fn Response::set_buffer_stream(self : Response, bytes : Array[Int32]) -> Unit {
  self.stream_state = Some(StreamBuffer(bytes))
  self.response_size_value = Some(bytes.length())
}

///|
pub fn Response::update(self : Response, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      let body_member = members.get("body")
      let stream_candidate = normalize_stream_state(members.get("stream"))
      self.update_code_and_details(members)
      self.original_request_value = match members.get("originalRequest") {
        Some(value) if @property.json_truthy(value) => {
          let request = Request::new(value)
          @property.PropertyOwner::owner_set_parent(request, Some(self))
          Some(request)
        }
        _ => self.original_request_value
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
      match body_member {
        Some(value) => self.body_value = Some(value)
        None => ()
      }
      let body_overrides = match body_member {
        Some(value) => response_body_is_stream_object(value)
        None => false
      }
      if body_overrides {
        self.stream_state = Some(StreamJson(body_member.unwrap()))
      } else {
        match stream_candidate {
          Some(stream) => self.stream_state = Some(stream)
          None => ()
        }
      }
      match stream_candidate {
        Some(stream) =>
          match response_stream_length(stream) {
            Some(length) => self.response_size_value = Some(length)
            None => ()
          }
        None => ()
      }
      match members.get("responseTime") {
        Some(value) => self.response_time_value = Some(value)
        None => ()
      }
      match members.get("downloadedBytes") {
        Some(value) => self.downloaded_bytes_value = Some(value)
        None => ()
      }
    }
    _ => ()
  }
}

///|
fn Response::update_code_and_details(
  self : Response,
  members : Map[String, Json],
) -> Unit {
  let code_member = members.get("code")
  match code_member {
    Some(Json::Null) => {
      self.code_value = None
      self.code_null = true
    }
    Some(Json::Number(value, ..)) => {
      self.code_value = Some(value.to_int())
      self.code_null = false
    }
    Some(Json::String(text)) => {
      self.code_value = Some(decimal_int(text))
      self.code_null = false
    }
    Some(_) => ()
    None => ()
  }
  let custom = match response_nonempty_string(members.get("reason")) {
    Some(value) => Some(value)
    None => response_nonempty_string(members.get("status"))
  }
  let code_name = if code_member is Some(_) {
    http_reason(self.code_value)
  } else {
    None
  }
  let details_name = match custom {
    Some(value) => Some(value)
    None => code_name
  }
  self.details_name_value = details_name
  match details_name {
    Some(value) => self.status_value = Some(value)
    None => ()
  }
}

///|
fn response_nonempty_string(value : Json?) -> String? {
  match value {
    Some(Json::String(text)) =>
      if text.length() > 0 {
        Some(text)
      } else {
        None
      }
    _ => None
  }
}

///|
fn response_body_is_stream_object(value : Json) -> Bool {
  match value {
    Json::Object(_) | Json::Array(_) => @property.json_truthy(value)
    _ => false
  }
}

///|
fn response_stream_length(stream : ResponseStreamState) -> Int32? {
  match stream {
    StreamBuffer(bytes) | StreamArrayBuffer(bytes) => Some(bytes.length())
    StreamJson(_) => None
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
fn normalize_stream_state(value : Json?) -> ResponseStreamState? {
  match value {
    None => None
    Some(Json::Object(fields)) => Some(normalize_stream_object(fields))
    Some(value) =>
      if @property.json_truthy(value) {
        Some(StreamJson(value))
      } else {
        None
      }
  }
}

///|
fn normalize_stream_object(fields : Map[String, Json]) -> ResponseStreamState {
  let kind = match fields.get("type") {
    Some(Json::String(text)) => text
    _ => ""
  }
  match (kind, fields.get("data")) {
    ("Buffer", Some(Json::Array(values))) =>
      StreamBuffer(response_numbers_to_bytes(values))
    ("Base64", Some(Json::String(text))) =>
      match base64_decode(text) {
        Some(bytes) => StreamBuffer(bytes)
        None => StreamJson(Json::object(fields))
      }
    _ => StreamJson(Json::object(fields))
  }
}

///|
fn response_numbers_to_bytes(values : Array[Json]) -> Array[Int32] {
  let bytes : Array[Int32] = []
  for value in values {
    match value {
      Json::Number(number, ..) => bytes.push(number.to_int() & 0xFF)
      _ => ()
    }
  }
  bytes
}

///|
fn response_decode_utf8_lossy(bytes : Array[Int32]) -> String {
  let data : Array[Byte] = bytes.map(fn(byte) { byte.to_byte() })
  @utf8.decode_lossy(Bytes::from_array(data))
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
  let fields : Map[String, Json] = Map([])
  let name = match self.details_name_value {
    Some(value) => Some(value)
    None => http_reason(self.code_value)
  }
  match name {
    Some(value) => fields.set("name", Json::string(value))
    None => ()
  }
  match http_reason(self.code_value) {
    Some(value) => fields.set("standardName", Json::string(value))
    None => ()
  }
  let detail = http_detail(self.code_value)
  if detail.length() > 0 {
    fields.set("detail", Json::string(detail))
  }
  match self.code_value {
    Some(code) => fields.set("code", Json::number(code.to_double()))
    None => if self.code_null { fields.set("code", Json::null()) }
  }
  Json::object(fields)
}

///|
pub fn Response::text(self : Response) -> String? {
  match self.stream_state {
    Some(StreamBuffer(bytes)) =>
      Some(decode_response_bytes(bytes, self.content_info().charset))
    Some(StreamArrayBuffer(bytes)) => Some(array_buffer_text(bytes))
    Some(StreamJson(Json::String(text))) => Some(text)
    Some(StreamJson(_)) => self.body_text()
    None =>
      match self.body_value {
        Some(Json::Object(_)) | Some(Json::Array(_)) =>
          Some(@variable.js_string(self.body_value.unwrap()))
        _ => self.body_text()
      }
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

///|
/// Errors raised by Response.json/jsonp. The message carries line/column,
/// a source line and a caret context; the response body is never mutated.
pub(all) suberror ResponseJsonError {
  JsonError(String)
}

///|
pub fn Response::json(self : Response, strict~ : Bool = false) -> Json raise {
  parse_response_json_text(self.text().unwrap_or(""), strict)
}

///|
pub fn Response::json_with_reviver(
  self : Response,
  reviver : (String, Json) -> Json? raise?,
  strict~ : Bool = false,
) -> Json? raise {
  let parsed = parse_response_json_text(self.text().unwrap_or(""), strict)
  apply_response_reviver(parsed, "", reviver)
}

///|
pub fn Response::jsonp(self : Response, strict~ : Bool = false) -> Json raise {
  parse_response_json_text(
    strip_response_jsonp(self.text().unwrap_or("")),
    strict,
  )
}

///|
pub fn Response::jsonp_with_reviver(
  self : Response,
  reviver : (String, Json) -> Json? raise?,
  strict~ : Bool = false,
) -> Json? raise {
  let parsed = parse_response_json_text(
    strip_response_jsonp(self.text().unwrap_or("")),
    strict,
  )
  apply_response_reviver(parsed, "", reviver)
}

///|
fn parse_response_json_text(text : String, strict : Bool) -> Json raise {
  let bom = response_json_bom_length(text)
  if bom > 0 && strict {
    raise ResponseJsonError::JsonError(
      "Unexpected byte order mark found in first " +
      bom.to_string() +
      " character(s)",
    )
  }
  let normalized = if bom > 0 { text[bom:].to_owned() } else { text }
  @json.parse(normalized) catch {
    error => {
      let full_reason = error.to_string()
      let position = response_json_position_from_message(
        normalized, full_reason,
      )
      let reason = match full_reason.find(" at line ") {
        Some(index) => full_reason[:index].to_owned()
        None => full_reason
      }
      raise ResponseJsonError::JsonError(
        response_json_error_message(normalized, position, reason),
      )
    }
  }
}

///|
fn response_json_position_from_message(
  input : String,
  message : String,
) -> @json.Position {
  let line = match message.find("line ") {
    Some(index) => response_json_parse_digits(message, index + 5).unwrap_or(1)
    None => 0
  }
  let column = match message.find("column ") {
    Some(index) => response_json_parse_digits(message, index + 7).unwrap_or(0)
    None => 0
  }
  if line <= 0 {
    response_json_end_position(input)
  } else {
    { line, column: if column > 0 { column } else { 0 }, }
  }
}

///|
fn response_json_parse_digits(text : String, start : Int32) -> Int32? {
  let mut index = start
  let mut value = 0
  let mut digits = 0
  while index < text.length() {
    match text.get(index) {
      Some(unit) if unit >= 0x30 && unit <= 0x39 => {
        value = value * 10 + (unit.to_int() - 0x30)
        digits += 1
        index += 1
      }
      _ => break
    }
  }
  if digits > 0 {
    Some(value)
  } else {
    None
  }
}

///|
fn response_json_bom_length(text : String) -> Int32 {
  if text.length() >= 1 &&
    (text.get(0) == Some(0xFEFF) || text.get(0) == Some(0xBBBF)) {
    1
  } else if text.length() >= 2 &&
    (
      (text.get(0) == Some(0x00FE) && text.get(1) == Some(0x00FF)) ||
      (text.get(0) == Some(0x00FF) && text.get(1) == Some(0x00FE))
    ) {
    2
  } else if text.length() >= 3 &&
    text.get(0) == Some(0x00EF) &&
    text.get(1) == Some(0x00BB) &&
    text.get(2) == Some(0x00BF) {
    3
  } else {
    0
  }
}

///|
fn response_json_end_position(text : String) -> @json.Position {
  let lines = text.split("\n").to_array()
  let line = if lines.length() == 0 { 1 } else { lines.length() }
  let last = if lines.length() == 0 {
    ""
  } else {
    lines[lines.length() - 1].to_owned()
  }
  { line, column: last.length(), }
}

///|
fn response_json_error_message(
  input : String,
  position : @json.Position,
  reason : String,
) -> String {
  let lines = input.split("\n").to_array()
  let line_number = if position.line < 1 { 1 } else { position.line }
  let line_text = if line_number - 1 < lines.length() {
    lines[line_number - 1].to_owned()
  } else {
    ""
  }
  let column = if position.column < 0 { 0 } else { position.column }
  let prefix = "No data, " + reason
  let label = if input.trim().length() == 0 {
    if input.length() == 0 {
      "empty input"
    } else {
      "only a whitespace"
    }
  } else {
    reason
  }
  let heading = if input.trim().length() == 0 {
    prefix
  } else {
    "JSON error: " + label
  }
  heading +
  " at line " +
  line_number.to_string() +
  ", column " +
  (column + 1).to_string() +
  "\n" +
  line_text +
  "\n" +
  " ".repeat(column) +
  "^"
}

///|
fn strip_response_jsonp(text : String) -> String {
  let mut result = text
  if result.length() > 0 &&
    result.get(0) != Some(0x7B) &&
    result.get(0) != Some(0x28) {
    match last_response_open_paren(result) {
      Some(index) => {
        let prefix = result[:index].to_owned()
        if !prefix.contains("\n") {
          result = result[index + 1:].to_owned()
        }
      }
      None => ()
    }
  }
  let mut index = 0
  while index < result.length() {
    if result.get(index) == Some(0x29) {
      let next = if index + 1 < result.length() {
        result.get(index + 1)
      } else {
        None
      }
      if next != Some(0x7D) {
        return result[:index].to_owned()
      }
    }
    index += 1
  }
  result
}

///|
fn last_response_open_paren(text : String) -> Int32? {
  let mut index = text.length() - 1
  while index >= 0 {
    if text.get(index) == Some(0x28) {
      return Some(index)
    }
    index -= 1
  }
  None
}

///|
fn apply_response_reviver(
  value : Json,
  key : String,
  reviver : (String, Json) -> Json? raise?,
) -> Json? raise {
  let replaced = match value {
    Json::Object(members) => {
      let result : Map[String, Json] = Map([])
      for entry in members.to_array() {
        let child_key = entry.0
        let child_value = entry.1
        match apply_response_reviver(child_value, child_key, reviver) {
          Some(updated) => result.set(child_key, updated)
          None => ()
        }
      }
      Json::object(result)
    }
    Json::Array(items) => {
      let result : Array[Json] = []
      for index, item in items {
        match apply_response_reviver(item, index.to_string(), reviver) {
          Some(updated) => result.push(updated)
          None => result.push(Json::null())
        }
      }
      Json::array(result)
    }
    _ => value
  }
  reviver(key, replaced)
}

///|
/// Exact JS-shaped size result: downloadedBytes numeric strings remain
/// strings and the total follows JS string concatenation for that case.
/// `size()` remains the typed numeric projection for MoonBit callers.
pub fn Response::size_json(self : Response) -> Json {
  let body_json = match response_numeric_json(self.downloaded_bytes_value) {
    Some(value) => value
    None =>
      match self.headers_value.get("Content-Length") {
        Some(value) =>
          match response_parse_numeric_int(value.trim().to_owned()) {
            Some(size) => Json::number(size.to_double())
            None =>
              match response_stream_byte_length(self.stream_state) {
                Some(size) => Json::number(size.to_double())
                None =>
                  match self.body_value {
                    Some(Json::Null) => Json::number(0)
                    Some(value) =>
                      Json::number(
                        utf8_length(@variable.js_string(value)).to_double(),
                      )
                    None => Json::number(0)
                  }
              }
          }
        None =>
          match response_stream_byte_length(self.stream_state) {
            Some(size) => Json::number(size.to_double())
            None =>
              match self.body_value {
                Some(Json::Null) => Json::number(0)
                Some(value) =>
                  Json::number(
                    utf8_length(@variable.js_string(value)).to_double(),
                  )
                None => Json::number(0)
              }
          }
      }
  }
  let header = self.size().header
  let total = match body_json {
    Json::String(text) if text.length() > 0 =>
      Json::string(text + header.to_string())
    Json::Number(value, ..) => Json::number(value + header.to_double())
    _ => Json::number(header.to_double())
  }
  Json::object({
    "body": body_json,
    "header": Json::number(header.to_double()),
    "total": total,
  })
}

///|
fn response_numeric_json(value : Json?) -> Json? {
  match value {
    Some(Json::Number(number, ..)) =>
      if number == number {
        Some(Json::number(number))
      } else {
        None
      }
    Some(Json::String(text)) =>
      if response_is_numeric(text) {
        Some(Json::string(text))
      } else {
        None
      }
    _ => None
  }
}

///|
pub fn Response::size(self : Response) -> ResponseSize {
  let content_length = match self.headers_value.get("Content-Length") {
    Some(value) => response_parse_numeric_int(value.trim().to_owned())
    None => None
  }
  let body = match response_numeric_int(self.downloaded_bytes_value) {
    Some(value) => value
    None =>
      match content_length {
        Some(value) => value
        None =>
          match response_stream_byte_length(self.stream_state) {
            Some(value) => value
            None =>
              match self.body_value {
                Some(Json::Null) => 0
                Some(value) => utf8_length(@variable.js_string(value))
                None => 0
              }
          }
      }
  }
  let code_text = match self.code_value {
    Some(value) => value.to_string()
    None => if self.code_null { "null" } else { "undefined" }
  }
  let reason = self.reason().unwrap_or("undefined")
  let header = ("HTTP/X.X " + code_text + " " + reason + "\r\n\r\n")
    .length()
    .to_int() +
    self.headers_value.content_size()
  { body, header, total: body + header, }
}

///|
fn response_numeric_int(value : Json?) -> Int32? {
  match value {
    Some(Json::Number(number, ..)) =>
      if number == number {
        Some(number.to_int())
      } else {
        None
      }
    Some(Json::String(text)) =>
      if response_is_numeric(text) {
        response_parse_int_prefix(text)
      } else {
        None
      }
    _ => None
  }
}

///|
fn response_parse_numeric_int(text : String) -> Int32? {
  if response_is_numeric(text) {
    response_parse_int_prefix(text)
  } else {
    None
  }
}

///|
fn response_is_numeric(text : String) -> Bool {
  let trimmed = text.trim().to_owned()
  if trimmed.length() == 0 {
    return false
  }
  try {
    match @json.parse(trimmed) {
      Json::Number(value, ..) => value == value
      _ => false
    }
  } catch {
    _ => false
  }
}

///|
fn response_parse_int_prefix(text : String) -> Int32? {
  let trimmed = text.trim().to_owned()
  let mut index = 0
  let mut sign = 1
  if index < trimmed.length() {
    match trimmed.get(index) {
      Some(0x2D) => {
        sign = -1
        index += 1
      }
      Some(0x2B) => index += 1
      _ => ()
    }
  }
  let mut value = 0
  let mut digits = 0
  while index < trimmed.length() {
    match trimmed.get(index) {
      Some(unit) if unit >= 0x30 && unit <= 0x39 => {
        value = value * 10 + (unit.to_int() - 0x30)
        digits += 1
        index += 1
      }
      _ => break
    }
  }
  if digits == 0 {
    None
  } else {
    Some(sign * value)
  }
}

///|
fn response_parse_double(text : String) -> Double? {
  let trimmed = text.trim().to_owned()
  if trimmed.length() == 0 {
    return None
  }
  try {
    match @json.parse(trimmed) {
      Json::Number(value, ..) => if value == value { Some(value) } else { None }
      _ => None
    }
  } catch {
    _ => None
  }
}

///|
fn response_stream_byte_length(stream : ResponseStreamState?) -> Int32? {
  match stream {
    Some(StreamBuffer(bytes)) | Some(StreamArrayBuffer(bytes)) =>
      Some(bytes.length())
    _ => None
  }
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
      let bytes = match response_stream_bytes(self.stream_state) {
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
  let content_encoding = match self.headers_value.get("Content-Encoding") {
    Some(value) if value.length() > 0 => Some(value)
    _ => None
  }
  match content_encoding {
    Some(value) => (Some(value), Some("header"))
    None => {
      let bytes = match self.stream_state {
        Some(StreamBuffer(bytes)) | Some(StreamArrayBuffer(bytes)) =>
          Some(bytes)
        Some(StreamJson(Json::String(text))) =>
          Some(response_string_units(text))
        _ =>
          match self.body_value {
            Some(Json::String(text)) => Some(response_string_units(text))
            _ => None
          }
      }
      match bytes {
        Some(data) if data.length() >= 3 &&
          data[0] == 0x1F &&
          data[1] == 0x8B &&
          data[2] == 0x08 => (Some("gzip"), Some("body"))
        _ => (None, None)
      }
    }
  }
}

///|
fn response_string_units(text : String) -> Array[Int32] {
  let units : Array[Int32] = []
  for ch in text {
    units.push(ch.to_int())
  }
  units
}

///|
pub fn Response::content_info(self : Response) -> ResponseContentInfo {
  let raw_type = self.headers_value.get("Content-Type")
  let detected = match raw_type {
    Some(value) if value.trim().length() > 0 => detect_mime(value)
    _ => sniff_response_stream(self.stream_state)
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
  let charset = response_charset_parameter(pieces)
  match mime_entry(source) {
    Some((mime_type, format, extension)) =>
      (
        charset,
        Some(source),
        if extension.length() > 0 {
          Some(extension)
        } else {
          None
        },
        Some(format),
        Some(mime_type),
      )
    None => {
      let (mime_type, format) = mime_guess(source)
      let extension = mime_extension_for(source)
      (
        charset,
        Some(source),
        if extension.length() > 0 {
          Some(extension)
        } else {
          None
        },
        Some(format),
        Some(mime_type),
      )
    }
  }
}

///|
fn earliest_keyword(text : String, keywords : Array[String]) -> String? {
  let mut result : String? = None
  let mut best : Int32 = text.length() + 1
  for keyword in keywords {
    match text.find(keyword) {
      Some(position) =>
        if position < best {
          best = position
          result = Some(keyword)
        }
      None => ()
    }
  }
  result
}

///|
fn mime_guess(source : String) -> (String, String) {
  let base = match source.find("/") {
    Some(index) => source[:index].to_owned()
    None => source
  }
  match earliest_keyword(base, ["audio", "video", "image", "text"]) {
    Some(kind) =>
      if kind == "text" {
        (
          kind,
          earliest_keyword(source, [
            "jsonp", "json", "xml", "html", "yaml", "vml", "webml", "script",
          ]).unwrap_or("plain"),
        )
      } else {
        (kind, kind)
      }
    None =>
      match
        earliest_keyword(source, [
          "jsonp", "json", "xml", "html", "yaml", "vml", "webml", "script",
        ]) {
        Some(format) => ("text", format)
        None =>
          match earliest_keyword(source, ["audio", "video", "image", "text"]) {
            Some(kind) => (kind, kind)
            None =>
              match
                earliest_keyword(base, ["application", "message", "multipart"]) {
                Some(kind) => (kind, "raw")
                None => ("unknown", "raw")
              }
          }
      }
  }
}

///|

///|
fn response_charset_parameter(pieces : Array[StringView]) -> String? {
  let mut result = "utf8"
  for index, raw in pieces {
    if index == 0 {
      continue
    }
    let param = raw.to_owned().trim().to_owned().to_lower()
    match param.find("=") {
      Some(equal) =>
        if param[:equal].trim() == "charset" {
          let mut value = param[equal + 1:].to_owned().trim().to_owned()
          if value.has_prefix("\"") &&
            value.has_suffix("\"") &&
            value.length() >= 2 {
            value = value[1:value.length() - 1].to_owned()
          }
          result = if value.length() == 0 || value == "utf-8" {
            "utf8"
          } else {
            value
          }
        }
      None => ()
    }
  }
  Some(result)
}

///|
fn sniff_response_stream(
  stream : ResponseStreamState?,
) -> (String?, String?, String?, String?, String?) {
  // file-type 3.9.0 accepts numeric indexed values with length > 1.
  // A raw ArrayBuffer has byteLength but does not have length or indices.
  match stream {
    Some(StreamBuffer(bytes)) if bytes.length() > 1 =>
      sniff_indexed(fn(offset) {
        bytes
        .get(offset)
        .map(fn(byte) { Json::number((byte & 0xFF).to_double()) })
      })
    Some(StreamJson(Json::Array(values))) if values.length() > 1 =>
      sniff_indexed(fn(offset) { values.get(offset) })
    Some(StreamJson(Json::Object(fields))) if @variable.js_number(
        @variable.json_to_value(fields.get("length")),
      ) >
      1.0 => sniff_indexed(fn(offset) { fields.get(offset.to_string()) })
    _ => detect_mime("text/plain")
  }
}

///|
fn sniff_indexed(
  get : (Int32) -> Json?,
) -> (String?, String?, String?, String?, String?) {
  for rule in sniff_rules() {
    if sniff_rule_matches(rule, get) {
      let (charset, source, _extension, format, mime_type) = detect_mime(
        rule.mime,
      )
      return (charset, source, Some(rule.ext), format, mime_type)
    }
  }
  detect_mime("text/plain")
}

///|
// Unlike the other predicates, MPEG checks toString(16)[0] == "b".
// For normal bytes that includes 0x0b as well as 0xb0..0xbf.
fn sniff_mpeg_marker(value : Json?) -> Bool {
  match value {
    Some(Json::Number(raw, ..)) => {
      let mut number = raw
      if number < 1.0 || number != number || number == 1.0 / 0.0 {
        return false
      }
      while number >= 16.0 {
        number /= 16.0
      }
      number >= 11.0 && number < 12.0
    }
    Some(Json::String(text)) => text.has_prefix("b")
    Some(Json::Array(items)) =>
      @variable.js_string(Json::array(items)).has_prefix("b")
    _ => false
  }
}

///|
fn sniff_rule_matches(rule : SniffRule, get : (Int32) -> Json?) -> Bool {
  for alternative in rule.alternatives {
    let mut matches = true
    for condition in alternative {
      let value = get(condition.offset)
      let matched = if rule.ext == "mpg" && condition.offset == 3 {
        sniff_mpeg_marker(value)
      } else {
        // JavaScript strict equality: raw numeric strings, fractional
        // numbers, missing slots, and out-of-range values never wrap.
        match value {
          Some(Json::Number(number, ..)) =>
            condition.values.any(fn(expected) { expected.to_double() == number })
          _ => false
        }
      }
      if !matched {
        matches = false
        break
      }
    }
    if matches {
      return true
    }
  }
  false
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
          let result : Map[String, Json] = Map([])
          let request = timing_operand(offset, "request")
          let socket = timing_operand(offset, "socket")
          let lookup = timing_operand(offset, "lookup")
          let connect = timing_operand(offset, "connect")
          let response = timing_operand(offset, "response")
          let end = timing_operand(offset, "end")
          let done = timing_operand(offset, "done")
          match offset.get("request") {
            Some(value) => result.set("prepare", value)
            None => ()
          }
          result.set("wait", timing_difference(socket, request))
          result.set("dns", timing_difference(lookup, socket))
          result.set("tcp", timing_difference(connect, lookup))
          let secure = match offset.get("secureConnect") {
            Some(value) if @property.json_truthy(value) =>
              timing_operand(offset, "secureConnect")
            _ => None
          }
          match secure {
            Some(handshake) => {
              result.set(
                "secureHandshake",
                timing_difference(Some(handshake), connect),
              )
              result.set(
                "firstByte",
                timing_difference(response, Some(handshake)),
              )
            }
            None =>
              result.set("firstByte", timing_difference(response, connect))
          }
          result.set("download", timing_difference(end, response))
          result.set("process", timing_difference(done, end))
          match offset.get("done") {
            Some(value) => result.set("total", value)
            None => ()
          }
          Some(Json::object(result))
        }
        _ => None
      }
    _ => None
  }
}

///|
fn timing_operand(fields : Map[String, Json], key : String) -> Double? {
  match fields.get(key) {
    Some(Json::Number(value, ..)) =>
      if value == value {
        Some(value)
      } else {
        None
      }
    Some(Json::String(text)) => response_parse_double(text)
    Some(Json::Null) => Some(0.0)
    _ => None
  }
}

///|
fn timing_difference(left : Double?, right : Double?) -> Json {
  match (left, right) {
    (Some(a), Some(b)) => Json::number(a - b)
    _ => Json::null()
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
pub fn Response::stream_bytes(self : Response) -> Array[Int32]? {
  response_stream_bytes(self.stream_state)
}

///|
pub fn Response::stream_json(self : Response) -> Json? {
  match self.stream_state {
    Some(StreamBuffer(bytes)) => Some(response_buffer_json(bytes))
    Some(StreamArrayBuffer(_)) => Some(Json::object({}))
    Some(StreamJson(value)) => Some(value)
    None => None
  }
}

///|
fn response_stream_bytes(stream : ResponseStreamState?) -> Array[Int32]? {
  match stream {
    Some(StreamBuffer(bytes)) | Some(StreamArrayBuffer(bytes)) => Some(bytes)
    _ => None
  }
}

///|
fn response_buffer_json(bytes : Array[Int32]) -> Json {
  Json::object({
    "type": Json::string("Buffer"),
    "data": Json::array(bytes.map(fn(byte) { Json::number(byte.to_double()) })),
  })
}

///|
/// Keeps the pre-existing `to_json` stream projection for old callers. Object
/// bodies used to be projected to the UTF-8 bytes of their JS string form; new
/// SDK/document paths use the richer stream state directly.
fn Response::legacy_stream_json(self : Response) -> Json? {
  match self.body_value {
    Some(Json::Object(_)) =>
      Some(
        response_buffer_json(
          utf8_bytes_of(@variable.js_string(self.body_value.unwrap())),
        ),
      )
    _ =>
      match self.stream_state {
        Some(StreamBuffer(bytes)) => Some(response_buffer_json(bytes))
        _ => None
      }
  }
}

///|
/// Strict fixed-SDK projection of a response: unknown model extensions are
/// omitted, underscore metadata stays under `_`, and internal `_details` never
/// escapes. `to_json` keeps the older extension-retaining MoonBit behavior.
pub fn Response::to_sdk_json(self : Response) -> Json {
  let fields : Map[String, Json] = Map([])
  for key in ["_", "id", "name", "disabled", "description"] {
    match self.property.field(key) {
      Some(value) => fields.set(key, value)
      None => ()
    }
  }
  match self.status_value {
    Some(value) => fields.set("status", Json::string(value))
    None => ()
  }
  match self.code_value {
    Some(value) => fields.set("code", Json::number(value.to_double()))
    None => if self.code_null { fields.set("code", Json::null()) }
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
  match self.original_request_value {
    Some(request) => fields.set("originalRequest", request.to_sdk_json())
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
    Some(value) => fields.set("downloadedBytes", value)
    None => ()
  }
  Json::object(fields)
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
  match self.legacy_stream_json() {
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
    Some(Json::Number(value, ..)) =>
      fields.set("downloadedBytes", Json::number(value))
    None => ()
    Some(_) => ()
  }
  Json::object(fields)
}

///|
pub fn Response::to_document_json(self : Response) -> Json {
  match self.to_json() {
    Json::Object(fields) => {
      if self.header_null {
        fields.set("header", Json::null())
      }
      if self.code_null {
        fields.set("code", Json::null())
      }
      match self.downloaded_bytes_value {
        Some(value) => fields.set("downloadedBytes", value)
        None => ()
      }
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

///|
/// Resolves the current full Response model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Response::to_object_resolved(
  self : Response,
  scope? : &@property.PropertyOwner,
  overrides~ : Array[&@property.VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : @property.DynamicVariables,
) -> Json raise @property.PropertyError {
  @property.to_object_resolved_json(
    self.to_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
pub fn Response::find_substitutions(self : Response) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
