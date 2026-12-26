///|
pub struct Certificate {
  property : @property.Property
  mut matches_value : UrlMatchPatternList?
  mut matches_null : Bool
  priv mut source_presence : (Bool, Bool, Bool)
  mut key_value : Json?
  mut cert_value : Json?
  mut pfx_value : Json?
  mut passphrase_value : Json?
}

///|
pub fn Certificate::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> Certificate {
  let certificate = {
    property: @property.Property::new(Some(definition)),
    matches_value: None,
    matches_null: false,
    source_presence: (false, false, false),
    key_value: None,
    cert_value: None,
    pfx_value: None,
    passphrase_value: None,
  }
  ensure_generated_id(certificate.property, id_source?)
  certificate.update(definition)
  certificate
}

///|
fn ensure_generated_id(
  property : @property.Property,
  id_source? : @property.IdSource,
) -> Unit {
  if property.id() is None {
    let source = match id_source {
      Some(value) => value
      None => @property.IdSource::random()
    }
    property.set_id(Some(source.next()))
  }
}

///|
pub fn Certificate::update(self : Certificate, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      match members.get("id") {
        Some(Json::String(id)) => self.property.set_id(Some(id))
        _ => ()
      }
      match members.get("name") {
        Some(Json::String(name)) => self.property.set_name(Some(name))
        _ => ()
      }
      match members.get("matches") {
        Some(Json::Array(values)) => {
          self.matches_value = Some(
            UrlMatchPatternList::new(parent=self, values~),
          )
          self.matches_null = false
        }
        Some(Json::Null) => {
          self.matches_value = None
          self.matches_null = true
        }
        _ => ()
      }
      self.source_presence = (
        members.contains("key"),
        members.contains("cert"),
        members.contains("pfx"),
      )
      self.key_value = Some(object_source(members.get("key")))
      self.cert_value = Some(object_source(members.get("cert")))
      self.pfx_value = Some(object_source(members.get("pfx")))
      if members.contains("passphrase") {
        self.passphrase_value = members.get("passphrase")
      }
    }
    _ => ()
  }
}

///|
fn object_source(value : Json?) -> Json {
  match value {
    Some(Json::Object(_)) => value.unwrap()
    Some(Json::Null) => Json::object({ "src": Json::null() })
    Some(item) => Json::object({ "src": item })
    None => Json::object({})
  }
}

///|
pub fn Certificate::can_apply_to(self : Certificate, text : String) -> Bool {
  if text.length() == 0 {
    return false
  }
  let url = Url::from_text(text)
  if url.protocol() != Some("https") {
    return false
  }
  match self.matches_value {
    Some(matches) => matches.matches_url(text)
    None => false
  }
}

///|
pub fn Certificate::can_apply_to_url(self : Certificate, url : Url) -> Bool {
  self.can_apply_to(url.to_string())
}

///|
pub fn Certificate::to_json(self : Certificate) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !["matches", "key", "cert", "pfx", "passphrase"].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.matches_value {
    Some(matches) => fields.set("matches", matches.to_json())
    None => if self.matches_null { fields.set("matches", Json::null()) }
  }
  match redact_source(self.key_value) {
    Some(value) => fields.set("key", value)
    None => ()
  }
  match redact_source(self.cert_value) {
    Some(value) => fields.set("cert", value)
    None => ()
  }
  match redact_source(self.pfx_value) {
    Some(value) => fields.set("pfx", value)
    None => ()
  }
  match self.passphrase_value {
    Some(value) => fields.set("passphrase", value)
    None => ()
  }
  Json::object(fields)
}

///|
/// Old release projection omits absent sources while retaining explicit empty
/// sources and applying the same certificate-material redaction.
pub fn Certificate::to_legacy_json(self : Certificate) -> Json {
  let value = self.to_json()
  if value is Json::Object(fields) {
    let (key, cert, pfx) = self.source_presence
    if !key {
      fields.remove("key")
    }
    if !cert {
      fields.remove("cert")
    }
    if !pfx {
      fields.remove("pfx")
    }
  }
  value
}

///|
fn redact_source(value : Json?) -> Json? {
  match value {
    Some(Json::Object(members)) => {
      let copy : Map[String, Json] = Map([])
      members.each(fn(key, value) { if key != "value" { copy.set(key, value) } })
      Some(Json::object(copy))
    }
    Some(value) => Some(value)
    None => None
  }
}

///|
pub struct CertificateList {
  items : @property.PropertyList[Certificate]
}

///|
pub fn CertificateList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> CertificateList {
  let certificates : Array[Certificate] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        certificates.push(Certificate::new(definition))
      }
    None => ()
  }
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(index_key="id"),
      populate=certificates,
    ),
  }
}

///|
pub fn CertificateList::resolve_one(
  self : CertificateList,
  url : String,
) -> Certificate? {
  self.items.find(fn(certificate) { certificate.can_apply_to(url) })
}

///|
pub fn CertificateList::resolve_one_url(
  self : CertificateList,
  url : Url,
) -> Certificate? {
  self.items.find(fn(certificate) { certificate.can_apply_to_url(url) })
}

///|
pub fn CertificateList::to_json(self : CertificateList) -> Json {
  self.items.to_json()
}

///|
pub struct ProxyConfig {
  property : @property.Property
  mut host_value : String
  mut match_value : UrlMatchPattern
  mut port_value : Int32
  mut tunnel_value : Bool
  mut bypass_value : UrlMatchPatternList?
  mut authenticate_value : Bool
  mut username_value : String?
  mut password_value : String?
  mut protocol_value : String
}

///|
pub fn ProxyConfig::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> ProxyConfig {
  let proxy = {
    property: @property.Property::new(Some(definition)),
    host_value: "",
    match_value: UrlMatchPattern::from_text("http+https://*:*/*"),
    port_value: 8080,
    tunnel_value: false,
    bypass_value: None,
    authenticate_value: false,
    username_value: None,
    password_value: None,
    protocol_value: "http",
  }
  ensure_generated_id(proxy.property, id_source?)
  proxy.update(definition)
  proxy
}

///|
pub fn ProxyConfig::update(self : ProxyConfig, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      match members.get("host") {
        Some(Json::String(host)) =>
          self.host_value = Url::from_text(host).get_host()
        _ => ()
      }
      match members.get("match") {
        Some(Json::String(pattern)) =>
          self.match_value = UrlMatchPattern::from_text(pattern)
        Some(Json::Object(match_fields)) =>
          match match_fields.get("pattern") {
            Some(Json::String(pattern)) =>
              self.match_value = UrlMatchPattern::from_text(pattern)
            _ => ()
          }
        _ => ()
      }
      match members.get("port") {
        Some(value) => {
          let port = @variable.js_number(@variable.Value(value)).to_int()
          if port != 0 {
            self.port_value = port
          }
        }
        None => ()
      }
      match members.get("tunnel") {
        Some(Json::True) => self.tunnel_value = true
        Some(Json::False) => self.tunnel_value = false
        _ => ()
      }
      match members.get("protocol") {
        Some(Json::String(protocol)) if allowed_proxy_protocol(protocol) =>
          self.protocol_value = protocol
        _ => ()
      }
      match members.get("disabled") {
        Some(Json::True) => self.property.set_disabled(true)
        Some(Json::False) => self.property.set_disabled(false)
        _ => ()
      }
      match members.get("authenticate") {
        Some(Json::True) => self.authenticate_value = true
        Some(Json::False) => self.authenticate_value = false
        _ => ()
      }
      match members.get("username") {
        Some(Json::String(value)) => self.username_value = Some(value)
        _ => ()
      }
      match members.get("password") {
        Some(Json::String(value)) => self.password_value = Some(value)
        _ => ()
      }
      match members.get("bypass") {
        Some(Json::Array(values)) =>
          self.bypass_value = Some(
            UrlMatchPatternList::new(parent=self, values~),
          )
        _ => ()
      }
    }
    _ => ()
  }
}

///|
fn allowed_proxy_protocol(protocol : String) -> Bool {
  ["http", "socks4", "socks4a", "socks5", "socks5h"].contains(protocol)
}

///|
pub fn ProxyConfig::update_protocols(
  self : ProxyConfig,
  protocols : Array[String],
) -> Unit {
  let separator = self.match_value.pattern().find("://")
  match separator {
    Some(index) => {
      let host_path = self.match_value.pattern()[index + 3:].to_owned()
      if host_path.length() == 0 {
        return
      }
      let updated : Array[String] = []
      for allowed in ["http", "https"] {
        if protocols.contains(allowed) {
          updated.push(allowed)
        }
      }
      let selected = if updated.length() == 0 {
        ["http", "https"]
      } else {
        updated
      }
      self.match_value.update(
        Json::object({
          "pattern": Json::string(
            join_strings(selected, "+") + "://" + host_path,
          ),
        }),
      )
    }
    None => ()
  }
}

///|
fn join_strings(values : Array[String], separator : String) -> String {
  let builder = StringBuilder(capacity=16)
  for index, value in values {
    if index > 0 {
      builder.write_string(separator)
    }
    builder.write_string(value)
  }
  builder.to_string()
}

///|
pub fn ProxyConfig::matches_url(self : ProxyConfig, text : String) -> Bool {
  let url = Url::from_text(text)
  let protocol = url.protocol().unwrap_or("http")
  if protocol != "http" && protocol != "https" {
    return false
  }
  let target = if url.protocol() is None { "http://" + text } else { text }
  match self.bypass_value {
    Some(bypass) if bypass.matches_url(target) => return false
    _ => ()
  }
  self.match_value.matches_url(target)
}

///|
pub fn ProxyConfig::matches_url_object(self : ProxyConfig, url : Url) -> Bool {
  self.matches_url(url.to_string())
}

///|
pub fn ProxyConfig::get_proxy_url(self : ProxyConfig) -> String {
  let mut auth = ""
  if self.authenticate_value {
    auth = encode_uri_component(self.username_value.unwrap_or(""))
    match self.password_value {
      Some(password) if password.length() > 0 =>
        auth += ":" + encode_uri_component(password)
      _ => ()
    }
    if auth.length() > 0 {
      auth += "@"
    }
  }
  self.protocol_value +
  "://" +
  auth +
  self.host_value +
  ":" +
  self.port_value.to_string()
}

///|
pub fn ProxyConfig::get_protocols(self : ProxyConfig) -> Array[String] {
  self.match_value.get_protocols()
}

///|
pub fn ProxyConfig::set_parent(
  self : ProxyConfig,
  parent : &@property.PropertyOwner,
) -> Unit {
  @property.PropertyOwner::owner_set_parent(self, Some(parent))
}

///|
pub fn Certificate::set_parent(
  self : Certificate,
  parent : &@property.PropertyOwner,
) -> Unit {
  @property.PropertyOwner::owner_set_parent(self, Some(parent))
}

///|
pub fn ProxyConfig::host(self : ProxyConfig) -> String {
  self.host_value
}

///|
pub fn ProxyConfig::pattern(self : ProxyConfig) -> String {
  self.match_value.pattern()
}

///|
pub fn ProxyConfig::disabled(self : ProxyConfig) -> Bool {
  self.property.is_disabled()
}

///|
pub fn ProxyConfig::to_json(self : ProxyConfig) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if ![
            "host", "match", "port", "tunnel", "bypass", "authenticate", "username",
            "password", "protocol",
          ].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  fields.set("host", Json::string(self.host_value))
  fields.set("match", self.match_value.to_json())
  fields.set("port", Json::number(self.port_value.to_double()))
  fields.set("tunnel", Json::boolean(self.tunnel_value))
  match self.bypass_value {
    Some(bypass) => fields.set("bypass", bypass.to_json())
    None => ()
  }
  fields.set("authenticate", Json::boolean(self.authenticate_value))
  match self.username_value {
    Some(value) => fields.set("username", Json::string(value))
    None => ()
  }
  match self.password_value {
    Some(value) => fields.set("password", Json::string(value))
    None => ()
  }
  fields.set("protocol", Json::string(self.protocol_value))
  Json::object(fields)
}

///|
pub struct ProxyConfigList {
  items : @property.PropertyList[ProxyConfig]
}

///|
pub fn ProxyConfigList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> ProxyConfigList {
  let proxies : Array[ProxyConfig] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        proxies.push(ProxyConfig::new(definition))
      }
    None => ()
  }
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(index_key="id"),
      populate=proxies,
    ),
  }
}

///|
pub fn ProxyConfigList::resolve(
  self : ProxyConfigList,
  url : String,
) -> ProxyConfig? {
  self.items.find(fn(proxy) { !proxy.disabled() && proxy.matches_url(url) })
}

///|
pub fn ProxyConfigList::resolve_url(
  self : ProxyConfigList,
  url : Url,
) -> ProxyConfig? {
  self.items.find(fn(proxy) {
    !proxy.disabled() && proxy.matches_url_object(url)
  })
}

///|
pub fn ProxyConfigList::to_json(self : ProxyConfigList) -> Json {
  self.items.to_json()
}

///|
pub impl @property.PropertyItem for Certificate with fn item_index_value(
  self,
  key,
) {
  match key {
    "id" => self.property.id()
    _ => None
  }
}

///|
pub impl @property.PropertyItem for Certificate with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Certificate with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Certificate with fn item_disabled(self) {
  self.property.is_disabled()
}

///|
pub impl @property.PropertyItem for Certificate with fn item_supports_update(
  _self,
) {
  true
}

///|
pub impl @property.PropertyItem for Certificate with fn item_update(
  self,
  source,
) {
  self.update(source.to_json())
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_lookup(self, key) {
  match key {
    "matches" => self.matches_value.map(fn(value) { value.to_json() })
    "key" => self.key_value
    "cert" => self.cert_value
    "pfx" => self.pfx_value
    "passphrase" => self.passphrase_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Certificate with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_index_value(
  self,
  key,
) {
  match key {
    "id" => self.property.id()
    _ => None
  }
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_disabled(self) {
  self.disabled()
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_supports_update(
  _self,
) {
  true
}

///|
pub impl @property.PropertyItem for ProxyConfig with fn item_update(
  self,
  source,
) {
  self.update(source.to_json())
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_lookup(self, key) {
  match key {
    "host" => Some(Json::string(self.host_value))
    "match" => Some(self.match_value.to_json())
    "port" => Some(Json::number(self.port_value.to_double()))
    "protocol" => Some(Json::string(self.protocol_value))
    "bypass" => self.bypass_value.map(fn(value) { value.to_json() })
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for ProxyConfig with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_raw_parent(
  self,
) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_is_list(
  _self,
) {
  true
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_lookup(
  _self,
  _key,
) {
  None
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_variables(
  _self,
) {
  None
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for CertificateList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_raw_parent(
  self,
) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_is_list(
  _self,
) {
  true
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_lookup(
  _self,
  _key,
) {
  None
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_variables(
  _self,
) {
  None
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for ProxyConfigList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}

///|
/// Resolves the current full Certificate model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Certificate::to_object_resolved(
  self : Certificate,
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
pub fn Certificate::find_substitutions(self : Certificate) -> Array[String] {
  @property.find_substitutions(self.to_json())
}

///|
/// Resolves the current full ProxyConfig model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn ProxyConfig::to_object_resolved(
  self : ProxyConfig,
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
pub fn ProxyConfig::find_substitutions(self : ProxyConfig) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
