///|
pub struct RequestSize {
  body : Int32
  header : Int32
  total : Int32
  source : String
}

///|
pub struct Request {
  property : @property.Property
  priv mut sdk_parent_explicit : Bool
  url_value : Url
  mut method_value : String
  mut headers_value : HeaderList
  mut body_value : RequestBody?
  mut auth_value : RequestAuth?
  mut proxy_value : ProxyConfig?
  mut certificate_value : Certificate?
  mut proxy_null : Bool
  mut certificate_null : Bool
}

///|
pub fn Request::new(definition : Json) -> Request {
  let normalized = match definition {
    Json::String(text) => Json::object({ "url": Json::string(text) })
    _ => definition
  }
  let initial_method = match normalized {
    Json::Object(members) =>
      if members.contains("method") {
        match members.get("method") {
          Some(Json::Null) | None => "GET"
          Some(value) => @variable.js_string(value).to_upper()
        }
      } else {
        "GET"
      }
    _ => "GET"
  }
  let request = {
    property: @property.Property::new(Some(normalized)),
    sdk_parent_explicit: false,
    url_value: Url::new(Json::object({})),
    method_value: initial_method,
    headers_value: HeaderList::new(),
    body_value: None,
    auth_value: None,
    proxy_value: None,
    certificate_value: None,
    proxy_null: false,
    certificate_null: false,
  }
  @property.PropertyOwner::owner_set_parent(request.url_value, Some(request))
  request.headers_value = match normalized {
    Json::Object(members) =>
      match members.get("header") {
        Some(Json::String(text)) => HeaderList::parse(text, parent=request)
        Some(Json::Array(values)) =>
          HeaderList::from_json(values, parent=request)
        Some(Json::Object(values)) =>
          HeaderList::from_object(values, parent=request)
        _ => HeaderList::new(parent=request)
      }
    _ => HeaderList::new(parent=request)
  }
  request.update(normalized)
  request
}

///|
pub fn Request::update(self : Request, definition : Json) -> Unit {
  let definition = match definition {
    Json::String(text) => Json::object({ "url": Json::string(text) })
    _ => definition
  }
  match definition {
    Json::Object(members) => {
      if members.contains("url") {
        self.url_value.update(members.get("url").unwrap_or(Json::null()))
      }
      match members.get("header") {
        Some(Json::String(text)) if text.length() > 0 =>
          self.headers_value.repopulate(Header::parse(text).map(Header::new))
        Some(Json::Array(values)) => {
          let headers : Array[Header] = []
          for value in values {
            match value {
              Json::String(text) => headers.push(Header::from_text(text))
              _ => headers.push(Header::new(value))
            }
          }
          self.headers_value.repopulate(headers)
        }
        Some(Json::Object(values)) =>
          self.headers_value.repopulate(HeaderList::from_object(values).all())
        _ => ()
      }
      if members.contains("method") {
        self.method_value = match members.get("method") {
          Some(Json::Null) | None => "GET"
          Some(value) => @variable.js_string(value).to_upper()
        }
      }
      if members.contains("body") {
        self.body_value = Some(
          RequestBody::new(members.get("body").unwrap_or(Json::null())),
        )
      }
      match self.body_value {
        Some(body) => body.set_parent(self)
        None => ()
      }
      match members.get("auth") {
        Some(value) if @property.json_truthy(value) =>
          self.auth_value = Some(RequestAuth::new(value, parent=self))
        _ => ()
      }
      if members.contains("proxy") {
        match members.get("proxy") {
          Some(value) if @property.json_truthy(value) => {
            let proxy = ProxyConfig::new(value)
            proxy.set_parent(self)
            self.proxy_value = Some(proxy)
            self.proxy_null = false
          }
          _ => {
            self.proxy_value = None
            self.proxy_null = true
          }
        }
      }
      if members.contains("certificate") {
        match members.get("certificate") {
          Some(value) if @property.json_truthy(value) => {
            let certificate = Certificate::new(value)
            certificate.set_parent(self)
            self.certificate_value = Some(certificate)
            self.certificate_null = false
          }
          _ => {
            self.certificate_value = None
            self.certificate_null = true
          }
        }
      }
    }
    _ => ()
  }
}

///|
pub fn Request::url(self : Request) -> Url {
  self.url_value
}

///|
pub fn Request::http_method(self : Request) -> String {
  self.method_value
}

///|
pub fn Request::headers(self : Request) -> HeaderList {
  self.headers_value
}

///|
pub fn Request::body(self : Request) -> RequestBody? {
  self.body_value
}

///|
pub fn Request::auth(self : Request) -> RequestAuth? {
  self.auth_value
}

///|
pub fn Request::proxy(self : Request) -> ProxyConfig? {
  self.proxy_value
}

///|
pub fn Request::certificate(self : Request) -> Certificate? {
  self.certificate_value
}

///|
pub fn Request::authorize_using(
  self : Request,
  name : String?,
  definition? : Json,
) -> Unit {
  match name {
    None => {
      self.auth_value = None
      return
    }
    Some(_) => ()
  }
  let name = name.unwrap()
  if !RequestAuth::is_valid_type(name) {
    return
  }
  let options = definition
  match self.auth_value {
    Some(auth) => {
      auth.clear(name)
      match options {
        Some(value) => auth.select(name, definition=value)
        None => auth.select(name)
      }
    }
    None => {
      let auth = RequestAuth::empty(parent=self)
      match options {
        Some(value) => auth.select(name, definition=value)
        None => auth.select(name)
      }
      self.auth_value = Some(auth)
    }
  }
}

///|
pub fn Request::authorize_definition(self : Request, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      let name = match members.get("type") {
        Some(Json::String(value)) => value
        _ => return
      }
      let options : Map[String, Json] = Map([])
      members.each(fn(key, value) {
        if key != "type" {
          options.set(key, value)
        }
      })
      self.authorize_using(Some(name), definition=Json::object(options))
    }
    _ => ()
  }
}

///|
pub fn Request::get_headers(
  self : Request,
  enabled~ : Bool = false,
  ignore_case~ : Bool = false,
  multi_value~ : Bool = false,
  sanitize_keys~ : Bool = false,
) -> Map[String, Json] {
  self.headers_value
  .inner()
  .to_object(
    exclude_disabled=enabled,
    case_sensitive=!ignore_case,
    multi_value~,
    sanitize_keys~,
  )
}

///|
pub fn Request::for_each_header(
  self : Request,
  callback : (Header) -> Unit,
) -> Unit {
  self.headers_value.all().each(callback)
}

///|
pub fn Request::for_each_header_with_context(
  self : Request,
  callback : (Header, Request) -> Unit,
) -> Unit {
  for header in self.headers_value.all() {
    callback(header, self)
  }
}

///|
pub fn Request::add_header(self : Request, definition : Json) -> Unit {
  match definition {
    Json::Null => ()
    Json::String(text) => self.headers_value.add(Header::from_text(text))
    _ => self.headers_value.add(Header::new(definition))
  }
}

///|
pub fn Request::add_header_value(self : Request, header : Header) -> Unit {
  self.headers_value.add(header)
}

///|
pub fn Request::remove_header(
  self : Request,
  key : String,
  ignore_case~ : Bool = false,
) -> Unit {
  if key.length() == 0 {
    return
  }
  self.headers_value
  .inner()
  .remove_if(fn(header) {
    if ignore_case {
      header.key().to_lower() == key.to_lower()
    } else {
      header.key() == key
    }
  })
}

///|

///|
pub fn Request::remove_header_value(
  self : Request,
  header : Header,
  ignore_case~ : Bool = false,
) -> Unit {
  self.remove_header(header.key(), ignore_case~)
}

///|
pub fn Request::upsert_header(self : Request, definition : Json) -> Unit {
  match definition {
    Json::Object(members) =>
      match members.get("key") {
        Some(Json::String(key)) if key.length() > 0 => {
          let mut existing : Header? = None
          for header in self.headers_value.all() {
            if header.key() == key {
              existing = Some(header)
              break
            }
          }
          match existing {
            Some(header) => header.set_value(members.get("value"))
            None => self.headers_value.add(Header::new(definition))
          }
        }
        _ => ()
      }
    _ => ()
  }
}

///|
pub fn Request::add_query_params(self : Request, text : String) -> Unit {
  self.url_value.add_query_params(text)
}

///|
pub fn Request::remove_query_params(
  self : Request,
  keys : Array[String],
) -> Unit {
  self.url_value.remove_query_params(keys)
}

///|
pub fn Request::size(self : Request) -> RequestSize {
  let target = self.url_value.get_path_with_query()
  let declared = self.headers_value.get("Content-Length")
  let (body, source) = match declared {
    Some(text) if numeric_text(text.trim().to_owned()) =>
      (parse_decimal(text), "CONTENT-LENGTH")
    _ =>
      match self.body_value {
        Some(body) => (utf8_length_request(body.to_string()), "COMPUTED")
        None => (0, "COMPUTED")
      }
  }
  let header = (self.method_value + " " + target + " HTTP/X.X\r\n\r\n")
    .length()
    .to_int() +
    self.headers_value.content_size()
  { body, header, total: body + header, source, }
}

///|
fn numeric_text(text : String) -> Bool {
  if text.length() == 0 {
    return false
  }
  for ch in text {
    if ch < '0' || ch > '9' {
      return false
    }
  }
  true
}

///|
fn parse_decimal(text : String) -> Int32 {
  let mut value = 0
  for ch in text.trim() {
    if ch < '0' || ch > '9' {
      return value
    }
    value = value * 10 + (ch.to_int() - 48)
  }
  value
}

///|
fn utf8_length_request(text : String) -> Int32 {
  let mut size = 0
  for ch in text {
    let code = ch.to_int()
    size += if code <= 0x7F {
      1
    } else if code <= 0x7FF {
      2
    } else if code <= 0xFFFF {
      3
    } else {
      4
    }
  }
  size
}

///|
pub fn Request::describe(
  self : Request,
  content : String,
  type_? : String,
) -> Unit {
  self.property.describe(content, type_?)
}

///|
pub fn Request::describe_json(
  self : Request,
  definition : Json,
  type_? : String,
) -> Unit {
  self.property.describe_json(definition, type_?)
}

///|
pub fn Request::meta(
  self : Request,
  keys? : Array[String],
) -> Map[String, Json] {
  self.property.meta(keys?)
}

///|
pub fn Request::parent(self : Request) -> &@property.PropertyOwner? {
  self.property.parent()
}

///|
pub fn Request::set_parent(
  self : Request,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.property.set_parent(parent)
  self.sdk_parent_explicit = true
}

///|
pub fn Request::for_each_parent(
  self : Request,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.property.for_each_parent(iterator, with_root~)
}

///|
pub fn Request::find_in_parents(self : Request, key : String) -> Json? {
  self.property.find_in_parents(key)
}

///|
pub fn Request::find_parent_containing(
  self : Request,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.property.find_parent_containing(predicate)
}

///|
pub fn Request::clone(self : Request) -> Request {
  Request::new(self.to_json())
}

///|
pub fn Request::to_json(self : Request) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !["url", "method", "header", "body", "auth", "proxy", "certificate"].contains(
            key,
          ) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  fields.set("url", self.url_value.to_json())
  fields.set("method", Json::string(self.method_value))
  if self.headers_value.count() > 0 {
    fields.set("header", self.headers_value.to_json())
  }
  match self.body_value {
    Some(body) => fields.set("body", body.to_json())
    None => ()
  }
  match self.auth_value {
    Some(auth) => fields.set("auth", auth.to_json())
    None => ()
  }
  match self.proxy_value {
    Some(proxy) => fields.set("proxy", proxy.to_json())
    None => if self.proxy_null { fields.set("proxy", Json::null()) }
  }
  match self.certificate_value {
    Some(certificate) => fields.set("certificate", certificate.to_json())
    None => if self.certificate_null { fields.set("certificate", Json::null()) }
  }
  Json::object(fields)
}

///|
pub fn Request::to_sdk_json(self : Request) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if ["id", "name", "disabled", "description", "_"].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  fields.set("url", self.url_value.to_sdk_json())
  fields.set("method", Json::string(self.method_value))
  if self.headers_value.count() > 0 {
    fields.set("header", self.headers_value.to_json())
  }
  match self.body_value {
    Some(body) => fields.set("body", body.to_sdk_json())
    None => ()
  }
  match self.auth_value {
    Some(auth) => fields.set("auth", auth.to_json())
    None => ()
  }
  match self.proxy_value {
    Some(proxy) => fields.set("proxy", proxy.to_json())
    None => if self.proxy_null { fields.set("proxy", Json::null()) }
  }
  match self.certificate_value {
    Some(certificate) => fields.set("certificate", certificate.to_json())
    None => if self.certificate_null { fields.set("certificate", Json::null()) }
  }
  Json::object(fields)
}

///|
pub fn Request::to_document_json(self : Request) -> Json {
  let result = self.to_json()
  match (result, self.property.field("auth")) {
    (Json::Object(fields), Some(Json::Null)) if self.auth_value is None =>
      fields.set("auth", Json::null())
    _ => ()
  }
  match (result, self.body_value) {
    (Json::Object(fields), Some(body)) =>
      fields.set("body", body.to_document_json())
    _ => ()
  }
  match (result, self.property.field("body")) {
    (Json::Object(fields), Some(Json::Null)) => fields.set("body", Json::null())
    _ => ()
  }
  result
}

///|
pub impl @property.PropertyOwner for Request with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Request with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Request with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Request with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Request with fn owner_lookup(self, key) {
  match key {
    "url" => Some(self.url_value.to_json())
    "method" => Some(Json::string(self.method_value))
    "header" => Some(self.headers_value.to_json())
    "body" => self.body_value.map(fn(body) { body.to_json() })
    "auth" => self.auth_value.map(fn(auth) { auth.to_json() })
    "proxy" => self.proxy_value.map(fn(proxy) { proxy.to_json() })
    "certificate" =>
      self.certificate_value.map(fn(certificate) { certificate.to_json() })
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Request with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for Request with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Request with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
/// Resolves the current full Request model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Request::to_object_resolved(
  self : Request,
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
pub fn Request::find_substitutions(self : Request) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
