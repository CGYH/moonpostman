///|
pub struct Header {
  property : @property.Property
  mut key_value : String
  mut value_value : Json?
  mut system_value : Json?
  mut disabled_value : Json?
}

///|
pub fn Header::new(definition : Json) -> Header {
  let header : Header = {
    property: @property.Property::new(Some(definition)),
    key_value: "",
    value_value: Some(Json::string("")),
    system_value: None,
    disabled_value: None,
  }
  header.update(definition)
  header
}

///|
pub fn Header::from_text(text : String, name? : String) -> Header {
  match name {
    Some(key) =>
      Header::new(
        Json::object({ "key": Json::string(key), "value": Json::string(text) }),
      )
    None => Header::new(Json::object(Header::parse_single(text)))
  }
}

///|
pub fn Header::update(self : Header, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      self.key_value = match members.get("key") {
        Some(Json::String(text)) => text
        _ => ""
      }
      self.value_value = Some(members.get("value").unwrap_or(Json::string("")))
      if members.contains("system") {
        self.system_value = members.get("system")
      }
      if members.contains("disabled") {
        self.disabled_value = members.get("disabled")
        self.property.set_disabled(self.disabled())
      }
    }
    _ => ()
  }
}

///|
pub fn Header::key(self : Header) -> String {
  self.key_value
}

///|
pub fn Header::value(self : Header) -> Json? {
  self.value_value
}

///|
pub fn Header::value_of(self : Header) -> Json? {
  self.value_value
}

///|
pub fn Header::disabled(self : Header) -> Bool {
  match self.disabled_value {
    Some(value) => @property.json_truthy(value)
    None => false
  }
}

///|
pub fn Header::set_value(self : Header, value : Json?) -> Unit {
  self.value_value = value
}

///|
pub fn Header::system(self : Header) -> Json? {
  self.system_value
}

///|
pub fn Header::to_string(self : Header) -> String {
  self.key_value + ": " + self.value_text()
}

///|
fn Header::value_text(self : Header) -> String {
  match self.value_value {
    Some(Json::String(text)) => text
    Some(value) => value.stringify()
    None => ""
  }
}

///|
pub fn Header::to_json(self : Header) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) => members.each(fn(k, v) { fields.set(k, v) })
    _ => ()
  }
  fields.set("key", Json::string(self.key_value))
  match self.value_value {
    Some(value) => fields.set("value", value)
    None => ()
  }
  match self.system_value {
    Some(value) => fields.set("system", value)
    None => ()
  }
  match self.disabled_value {
    Some(value) => fields.set("disabled", value)
    None => ()
  }
  Json::object(fields)
}

///|
pub fn Header::parse_single(text : String) -> Map[String, Json] {
  let fields : Map[String, Json] = Map([])
  let index = text.find(":").unwrap_or(-1)
  let actual = if index < 0 { text.length() } else { index }
  let key = text[:actual].to_owned().trim().to_owned()
  let value = if index < 0 {
    text[actual + 1:].to_owned().trim().to_owned()
  } else {
    text[actual + 1:].to_owned().trim().to_owned()
  }
  fields.set("key", Json::string(key))
  fields.set("value", Json::string(value))
  fields
}

///|
pub fn Header::parse(text : String) -> Array[Json] {
  let normalized = text
    .replace_all(old="\r\n ", new=" ")
    .replace_all(old="\r\n\t", new="\t")
  let result : Array[Json] = []
  for line in normalized.split("\n") {
    let owned = line.to_owned()
    let colon = owned.find(":").unwrap_or(-1)
    if colon <= 0 {
      continue
    }
    let key = owned[:colon].to_owned()
    if key.trim().length() == 0 || key.contains(" ") || key.contains("\t") {
      continue
    }
    let value = owned[colon + 1:].to_owned().trim().to_owned()
    result.push(
      Json::object({ "key": Json::string(key), "value": Json::string(value) }),
    )
  }
  result
}

///|
pub fn Header::unparse(headers : Array[Header], separator? : String) -> String {
  let separator = separator.unwrap_or("\r\n")
  let builder = StringBuilder(capacity=32)
  for header in headers {
    if !header.disabled() {
      builder.write_string(header.to_string())
      builder.write_string(separator)
    }
  }
  builder.to_string()
}

///|
pub impl @property.PropertyOwner for Header with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Header with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Header with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Header with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Header with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Header with fn owner_lookup(self, key) {
  match key {
    "key" => Some(Json::string(self.key_value))
    "value" => self.value_value
    "system" => self.system_value
    "disabled" => self.disabled_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Header with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Header with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for Header with fn item_index_value(self, key) {
  match key {
    "key" => Some(self.key_value)
    _ => @property.PropertyItem::item_index_value(self.property, key)
  }
}

///|
pub impl @property.PropertyItem for Header with fn item_value(self) {
  self.value_value.unwrap_or(Json::null())
}

///|
pub impl @property.PropertyItem for Header with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Header with fn item_disabled(self) {
  self.disabled()
}

///|
pub impl @property.PropertyItem for Header with fn item_supports_update(_self) {
  true
}

///|
pub impl @property.PropertyItem for Header with fn item_update(self, source) {
  self.update(source.to_json())
}
