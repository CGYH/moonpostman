///|
pub struct FormParam {
  property : @property.Property
  mut key_value : String
  mut value_value : Json?
  mut type_value : Json?
  mut src_value : Json?
  mut content_type_value : Json?
  mut file_name_value : Json?
}

///|
pub fn FormParam::new(definition : Json) -> FormParam {
  let param = {
    property: @property.Property::new(Some(definition)),
    key_value: "",
    value_value: Some(Json::string("")),
    type_value: None,
    src_value: None,
    content_type_value: None,
    file_name_value: None,
  }
  match definition {
    Json::Object(members) => {
      param.key_value = match members.get("key") {
        Some(Json::String(text)) => text
        _ => ""
      }
      param.value_value = match members.get("value") {
        Some(value) if @property.json_truthy(value) => Some(value)
        _ => Some(Json::string(""))
      }
      param.type_value = members.get("type")
      param.src_value = members.get("src")
      param.content_type_value = members.get("contentType")
      param.file_name_value = members.get("fileName")
    }
    _ => ()
  }
  param
}

///|
/// The fixed SDK exposes FormParam.parse as `_.noop`; parsing is intentionally
/// not implemented, and callers should parse urlencoded text with
/// `QueryParam.parse`.
pub fn FormParam::parse(_text : String) -> Array[Json] {
  []
}

///|
pub fn FormParam::describe(
  self : FormParam,
  content : String,
  type_? : String,
) -> Unit {
  self.property.describe(content, type_?)
}

///|
pub fn FormParam::describe_json(
  self : FormParam,
  definition : Json,
  type_? : String,
) -> Unit {
  self.property.describe_json(definition, type_?)
}

///|
pub fn FormParam::meta(
  self : FormParam,
  keys? : Array[String],
) -> Map[String, Json] {
  self.property.meta(keys?)
}

///|
pub fn FormParam::parent(self : FormParam) -> &@property.PropertyOwner? {
  self.property.parent()
}

///|
pub fn FormParam::set_parent(
  self : FormParam,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.property.set_parent(parent)
}

///|
pub fn FormParam::for_each_parent(
  self : FormParam,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.property.for_each_parent(iterator, with_root~)
}

///|
pub fn FormParam::find_in_parents(self : FormParam, key : String) -> Json? {
  self.property.find_in_parents(key)
}

///|
pub fn FormParam::find_parent_containing(
  self : FormParam,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.property.find_parent_containing(predicate)
}

///|
pub fn FormParam::from_parts(key : String, value : Json) -> FormParam {
  FormParam::new(Json::object({ "key": Json::string(key), "value": value }))
}

///|
pub fn FormParam::key(self : FormParam) -> String {
  self.key_value
}

///|
pub fn FormParam::value(self : FormParam) -> Json? {
  self.value_value
}

///|
pub fn FormParam::value_of(self : FormParam) -> Json? {
  self.value_value
}

///|
pub fn FormParam::type_name(self : FormParam) -> Json? {
  self.type_value
}

///|
pub fn FormParam::src(self : FormParam) -> Json? {
  self.src_value
}

///|
pub fn FormParam::content_type(self : FormParam) -> Json? {
  self.content_type_value
}

///|
pub fn FormParam::file_name(self : FormParam) -> Json? {
  self.file_name_value
}

///|
pub fn FormParam::to_string(self : FormParam) -> String {
  let value = match self.value_value {
    Some(Json::String(text)) => text
    Some(value) => @variable.js_string(value)
    None => ""
  }
  self.key_value + "=" + value
}

///|
pub fn FormParam::to_json(self : FormParam) -> Json {
  let fields : Map[String, Json] = Map([])
  let is_file = self.type_value == Some(Json::string("file"))
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(k, v) {
        if !["key", "value", "type", "src", "contentType", "fileName"].contains(
            k,
          ) {
          fields.set(k, v)
        }
      })
    _ => ()
  }
  fields.set("key", Json::string(self.key_value))
  match self.value_value {
    Some(Json::String(text)) =>
      if !is_file || text.length() > 0 {
        fields.set("value", Json::string(text))
      }
    Some(value) => if !is_file { fields.set("value", value) }
    None => ()
  }
  match self.type_value {
    Some(value) => fields.set("type", value)
    None => ()
  }
  match self.src_value {
    Some(value) => fields.set("src", value)
    None => ()
  }
  match self.content_type_value {
    Some(value) => fields.set("contentType", value)
    None => ()
  }
  match self.file_name_value {
    Some(value) => fields.set("fileName", value)
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_lookup(self, key) {
  match key {
    "key" => Some(Json::string(self.key_value))
    "value" => self.value_value
    "type" => self.type_value
    "src" => self.src_value
    "contentType" => self.content_type_value
    "fileName" => self.file_name_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for FormParam with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for FormParam with fn item_index_value(
  self,
  key,
) {
  match key {
    "key" => Some(self.key_value)
    _ => @property.PropertyItem::item_index_value(self.property, key)
  }
}

///|
pub impl @property.PropertyItem for FormParam with fn item_value(self) {
  self.value_value.unwrap_or(Json::null())
}

///|
pub impl @property.PropertyItem for FormParam with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for FormParam with fn item_disabled(self) {
  self.property.is_disabled()
}

///|
pub impl @property.PropertyItem for FormParam with fn item_supports_update(
  _self,
) {
  true
}

///|
pub impl @property.PropertyItem for FormParam with fn item_update(self, source) {
  match source.to_json() {
    Json::Object(members) => {
      self.key_value = match members.get("key") {
        Some(Json::String(text)) => text
        _ => ""
      }
      self.value_value = Some(members.get("value").unwrap_or(Json::string("")))
      self.type_value = members.get("type")
      self.src_value = members.get("src")
      self.content_type_value = members.get("contentType")
      self.file_name_value = members.get("fileName")
    }
    _ => ()
  }
}

///|
/// Resolves the current full FormParam model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn FormParam::to_object_resolved(
  self : FormParam,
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
pub fn FormParam::find_substitutions(self : FormParam) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
