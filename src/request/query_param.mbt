///|
pub struct QueryParam {
  property : @property.Property
  mut key_value : Json?
  mut value_value : Json?
  mut system_value : Json?
  mut disabled_value : Json?
}

///|
pub fn QueryParam::new(definition : Json) -> QueryParam {
  let param : QueryParam = {
    property: @property.Property::new(Some(definition)),
    key_value: None,
    value_value: None,
    system_value: None,
    disabled_value: None,
  }
  match definition {
    Json::String(text) => {
      let parsed = QueryParam::parse_single(text)
      param.key_value = parsed.get("key")
      param.value_value = parsed.get("value")
    }
    Json::Object(members) => {
      param.key_value = members.get("key")
      param.value_value = members.get("value")
      if members.contains("system") {
        param.system_value = members.get("system")
      }
      param.disabled_value = members.get("disabled")
      param.property.set_disabled(param.disabled())
    }
    _ => ()
  }
  param
}

///|
pub fn QueryParam::from_text(text : String) -> QueryParam {
  QueryParam::new(Json::object(QueryParam::parse_single(text)))
}

///|
/// Updates key and value only. `system` changes only when present in an object
/// definition; `disabled` is deliberately untouched, matching the upstream
/// QueryParam.update method (unlike the list trait's update).
pub fn QueryParam::update(self : QueryParam, definition : Json) -> Unit {
  match definition {
    Json::String(text) => {
      let parsed = QueryParam::parse_single(text)
      self.key_value = parsed.get("key")
      self.value_value = parsed.get("value")
    }
    Json::Object(members) => {
      self.key_value = members.get("key")
      self.value_value = members.get("value")
      if members.contains("system") {
        self.system_value = members.get("system")
      }
    }
    _ => {
      self.key_value = None
      self.value_value = None
    }
  }
}

///|
pub fn QueryParam::describe(
  self : QueryParam,
  content : String,
  type_? : String,
) -> Unit {
  self.property.describe(content, type_?)
}

///|
pub fn QueryParam::describe_json(
  self : QueryParam,
  definition : Json,
  type_? : String,
) -> Unit {
  self.property.describe_json(definition, type_?)
}

///|
pub fn QueryParam::meta(
  self : QueryParam,
  keys? : Array[String],
) -> Map[String, Json] {
  self.property.meta(keys?)
}

///|
pub fn QueryParam::parent(self : QueryParam) -> &@property.PropertyOwner? {
  self.property.parent()
}

///|
pub fn QueryParam::set_parent(
  self : QueryParam,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.property.set_parent(parent)
}

///|
pub fn QueryParam::for_each_parent(
  self : QueryParam,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.property.for_each_parent(iterator, with_root~)
}

///|
pub fn QueryParam::find_in_parents(self : QueryParam, key : String) -> Json? {
  self.property.find_in_parents(key)
}

///|
pub fn QueryParam::find_parent_containing(
  self : QueryParam,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.property.find_parent_containing(predicate)
}

///|
pub fn QueryParam::key(self : QueryParam) -> Json? {
  self.key_value
}

///|
pub fn QueryParam::value(self : QueryParam) -> Json? {
  self.value_value
}

///|
pub fn QueryParam::system(self : QueryParam) -> Json? {
  self.system_value
}

///|
pub fn QueryParam::disabled(self : QueryParam) -> Bool {
  self.property.is_disabled()
}

///|
pub fn QueryParam::strictly_disabled(self : QueryParam) -> Bool {
  self.disabled_value == Some(Json::boolean(true))
}

///|
pub fn QueryParam::value_of(self : QueryParam) -> String {
  match self.value_value {
    Some(Json::String(text)) => text
    _ => ""
  }
}

///|
pub fn QueryParam::to_string(self : QueryParam) -> String {
  QueryParam::unparse_single(self.key_value, self.value_value)
}

///|
pub fn QueryParam::to_json(self : QueryParam) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(k, v) {
        if k != "key" && k != "value" && k != "system" && k != "disabled" {
          fields.set(k, v)
        }
      })
    _ => ()
  }
  match self.key_value {
    Some(value) => fields.set("key", value)
    None => ()
  }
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
pub fn QueryParam::parse_single(text : String) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  let index = text.find("=").unwrap_or(-1)
  if index < 0 {
    result.set("key", Json::string(text))
    result.set("value", Json::null())
  } else {
    result.set("key", Json::string(text[:index].to_owned()))
    result.set("value", Json::string(text[index + 1:].to_owned()))
  }
  result
}

///|
pub fn QueryParam::parse(text : String) -> Array[Json] {
  let result : Array[Json] = []
  let parts = text.split("&").to_array()
  for index, part in parts {
    if part.length() == 0 && index < parts.length() - 1 {
      result.push(Json::object({ "key": Json::null(), "value": Json::null() }))
    } else {
      result.push(Json::object(QueryParam::parse_single(part.to_owned())))
    }
  }
  result
}

///|
pub fn QueryParam::unparse(params : Array[QueryParam]) -> String {
  let builder = StringBuilder(capacity=32)
  let mut first = true
  for param in params {
    if param.strictly_disabled() {
      continue
    }
    if !first {
      builder.write_char('&')
    }
    first = false
    builder.write_string(param.to_string())
  }
  builder.to_string()
}

///|
pub fn QueryParam::unparse_object(params : Map[String, Json]) -> String {
  let builder = StringBuilder(capacity=32)
  let mut first = true
  params.each(fn(key, value) {
    if !first {
      builder.write_char('&')
    }
    first = false
    builder.write_string(
      QueryParam::unparse_single(Some(Json::string(key)), Some(value)),
    )
  })
  builder.to_string()
}

///|
pub fn QueryParam::unparse_single(key : Json?, value : Json?) -> String {
  let mut result = match key {
    Some(Json::String(text)) => normalize_param(text, true)
    _ => ""
  }
  match value {
    Some(Json::String(text)) => result += "=" + normalize_param(text, false)
    _ => ()
  }
  result
}

///|
fn normalize_param(text : String, encode_equals : Bool) -> String {
  let builder = StringBuilder(capacity=text.length())
  let mut index = 0
  while index < text.length() {
    match variable_at(text, index) {
      Some(end) => {
        builder.write_string(text[index:end].to_owned())
        index = end
      }
      None => {
        match text.get(index) {
          Some(unit) =>
            match unit {
              0x26 => builder.write_string("%26")
              0x23 => builder.write_string("%23")
              0x3D =>
                if encode_equals {
                  builder.write_string("%3D")
                } else {
                  builder.write_char('=')
                }
              _ => builder.write_char(Int32::unsafe_to_char(unit.to_int()))
            }
          None => ()
        }
        index += 1
      }
    }
  }
  builder.to_string()
}

///|
fn variable_at(text : String, start : Int32) -> Int32? {
  if start + 1 >= text.length() ||
    text.get(start) != Some(0x7B) ||
    text.get(start + 1) != Some(0x7B) {
    return None
  }
  let mut index = start + 2
  while index + 1 < text.length() {
    if text.get(index) == Some(0x7D) && text.get(index + 1) == Some(0x7D) {
      return Some(index + 2)
    }
    if text.get(index) == Some(0x7B) {
      return None
    }
    index += 1
  }
  None
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_lookup(self, key) {
  match key {
    "key" => self.key_value
    "value" => self.value_value
    "system" => self.system_value
    "disabled" => self.disabled_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for QueryParam with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_index_value(
  self,
  key,
) {
  match key {
    "key" =>
      match self.key_value {
        Some(Json::String(text)) => Some(text)
        _ => None
      }
    _ => @property.PropertyItem::item_index_value(self.property, key)
  }
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_value(self) {
  self.value_value.unwrap_or(Json::null())
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_disabled(self) {
  self.strictly_disabled()
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_supports_update(
  _self,
) {
  true
}

///|
pub impl @property.PropertyItem for QueryParam with fn item_update(self, source) {
  self.update(source.to_json())
}

///|
/// Resolves the current full QueryParam model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn QueryParam::to_object_resolved(
  self : QueryParam,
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
pub fn QueryParam::find_substitutions(self : QueryParam) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
