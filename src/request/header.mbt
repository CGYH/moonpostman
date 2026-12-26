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
  match definition {
    Json::String(text) =>
      header.update(Json::object(Header::parse_single(text)))
    _ => header.update(definition)
  }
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
pub fn Header::create(definition : Json, name? : String) -> Header {
  match (definition, name) {
    (Json::String(text), Some(key)) => Header::from_text(text, name=key)
    (Json::String(text), None) => Header::from_text(text)
    _ => Header::new(definition)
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
    Json::String(_) => {
      self.key_value = ""
      self.value_value = Some(Json::string(""))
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
    Some(value) => @variable.js_string(value)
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
pub fn Header::unparse_single(header : Header) -> String {
  header.to_string()
}

///|
pub fn Header::describe(
  self : Header,
  content : String,
  type_? : String,
) -> Unit {
  self.property.describe(content, type_?)
}

///|
pub fn Header::describe_json(
  self : Header,
  definition : Json,
  type_? : String,
) -> Unit {
  self.property.describe_json(definition, type_?)
}

///|
pub fn Header::meta(self : Header, keys? : Array[String]) -> Map[String, Json] {
  self.property.meta(keys?)
}

///|
pub fn Header::parent(self : Header) -> &@property.PropertyOwner? {
  self.property.parent()
}

///|
pub fn Header::set_parent(
  self : Header,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.property.set_parent(parent)
}

///|
pub fn Header::for_each_parent(
  self : Header,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.property.for_each_parent(iterator, with_root~)
}

///|
pub fn Header::find_in_parents(self : Header, key : String) -> Json? {
  self.property.find_in_parents(key)
}

///|
pub fn Header::find_parent_containing(
  self : Header,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.property.find_parent_containing(predicate)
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
pub fn Header::parse(
  text : String,
  legacy_unfold~ : Bool = false,
) -> Array[Json] {
  let source = if legacy_unfold {
    text.replace_all(old="\r\n ", new=" ").replace_all(old="\r\n\t", new="\t")
  } else {
    text
  }
  let result : Array[Json] = []
  for line in source.split("\n") {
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

///|
/// Resolves the current full Header model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Header::to_object_resolved(
  self : Header,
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
pub fn Header::find_substitutions(self : Header) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
