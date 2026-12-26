///|
pub(all) enum VariableType {
  Any
  String
  Boolean
  Number
  Array
  Object
}

///|
pub fn VariableType::name(self : VariableType) -> String {
  match self {
    Any => "any"
    String => "string"
    Boolean => "boolean"
    Number => "number"
    Array => "array"
    Object => "object"
  }
}

///|
pub fn VariableType::parse(name : String) -> VariableType? {
  match name.to_lower() {
    "any" => Some(Any)
    "string" => Some(String)
    "boolean" => Some(Boolean)
    "number" => Some(Number)
    "array" => Some(Array)
    "object" => Some(Object)
    _ => None
  }
}

///|
/// An extension type converter. It mirrors the reference `Variable.types`
/// extension entries with explicit typed closures.
pub struct VariableConverter {
  convert_in : (VariableValue) -> VariableValue
  convert_out : (VariableValue) -> VariableValue
}

///|
pub fn VariableConverter::new(
  convert_in : (VariableValue) -> VariableValue,
  convert_out : (VariableValue) -> VariableValue,
) -> VariableConverter {
  { convert_in, convert_out, }
}

///|
let custom_variable_types : Map[String, VariableConverter] = Map([])

///|
pub fn register_variable_type(
  name : String,
  converter : VariableConverter,
) -> Unit {
  custom_variable_types.set(name.to_lower(), converter)
}

///|
pub fn unregister_variable_type(name : String) -> Unit {
  custom_variable_types.remove(name.to_lower())
}

///|
pub fn is_registered_variable_type(name : String) -> Bool {
  custom_variable_types.contains(name.to_lower())
}

///|
pub struct Variable {
  property : @property.Property
  mut key_value : Json?
  mut type_value : VariableType
  mut custom_type : String?
  mut raw_value : VariableValue
  mut system_value : Json?
  mut secret_value : Json?
  mut disabled_value : Json?
  mut source_value : Json?
  mut provider : (() -> Json)?
}

///|
fn Variable::with_property(property : @property.Property) -> Variable {
  {
    property,
    key_value: None,
    type_value: Any,
    custom_type: None,
    raw_value: Undefined,
    system_value: None,
    secret_value: None,
    disabled_value: None,
    source_value: None,
    provider: None,
  }
}

///|
pub fn Variable::new(definition : Json?) -> Variable {
  let variable = Variable::with_property(@property.Property::new(definition))
  match definition {
    Some(root) =>
      variable.property.retain_fields(root, [
        "key", "value", "type", "system", "secret", "disabled", "source",
      ])
    None => ()
  }
  match definition {
    Some(Json::Object(members)) => {
      variable.key_value = members.get("key")
      variable.update(definition)
    }
    _ => ()
  }
  variable
}

///|
pub fn Variable::empty() -> Variable {
  Variable::with_property(@property.Property::empty())
}

///|
/// Constructs a variable whose value is produced lazily. The provider is
/// evaluated on each get and is not cached.
pub fn Variable::new_with_provider(
  definition : Json?,
  provider : () -> Json,
) -> Variable {
  let variable = Variable::new(definition)
  variable.set_provider(provider)
  variable
}

///|
pub fn Variable::set_provider(self : Variable, provider : () -> Json) -> Unit {
  self.provider = Some(provider)
  self.raw_value = Undefined
}

///|
pub fn Variable::has_provider(self : Variable) -> Bool {
  self.provider is Some(_)
}

///|
pub fn Variable::clear_provider(self : Variable) -> Unit {
  self.provider = None
  self.raw_value = Undefined
}

///|
pub fn Variable::from_parts(
  key : String,
  value : Json,
  type_? : String,
) -> Variable {
  let fields : Map[String, Json] = Map([])
  fields.set("key", Json::string(key))
  fields.set("value", value)
  match type_ {
    Some(name) => fields.set("type", Json::string(name))
    None => ()
  }
  Variable::new(Some(Json::object(fields)))
}

///|
pub fn Variable::property(self : Variable) -> @property.Property {
  self.property
}

///|
pub fn Variable::key(self : Variable) -> Json? {
  self.key_value
}

///|
pub fn Variable::key_string(self : Variable) -> String? {
  match self.key_value {
    Some(Json::String(text)) => Some(text)
    _ => None
  }
}

///|
pub fn Variable::type_name(self : Variable) -> String {
  match self.custom_type {
    Some(name) => name
    None => self.type_value.name()
  }
}

///|
pub fn Variable::raw(self : Variable) -> VariableValue {
  self.raw_value
}

///|
pub fn Variable::system(self : Variable) -> Json? {
  self.system_value
}

///|
pub fn Variable::secret(self : Variable) -> Json? {
  self.secret_value
}

///|
pub fn Variable::source(self : Variable) -> Json? {
  self.source_value
}

///|
pub fn Variable::disabled(self : Variable) -> Bool {
  match self.disabled_value {
    Some(value) => @property.json_truthy(value)
    None => false
  }
}

///|
pub fn Variable::disabled_raw(self : Variable) -> Json? {
  self.disabled_value
}

///|
pub fn Variable::description_content(self : Variable) -> String? {
  self.property.description_content()
}

///|
pub fn Variable::description_type(self : Variable) -> String? {
  self.property.description_type()
}

///|
pub fn Variable::get(self : Variable) -> VariableValue {
  match self.provider {
    Some(value) => self.cast_out(Value(value()))
    None => self.cast_out(self.raw_value)
  }
}

///|
pub fn Variable::set(self : Variable, value : VariableValue) -> Unit {
  self.provider = None
  self.raw_value = self.cast_in(value)
}

///|
pub fn Variable::value_of(
  self : Variable,
  value? : VariableValue,
) -> VariableValue {
  match value {
    Some(new_value) => self.set(new_value)
    None => ()
  }
  self.get()
}

///|
pub fn Variable::cast(self : Variable, value : VariableValue) -> VariableValue {
  self.cast_out(value)
}

///|
fn Variable::cast_in(self : Variable, value : VariableValue) -> VariableValue {
  match self.custom_type {
    Some(name) =>
      match custom_variable_types.get(name) {
        Some(converter) => (converter.convert_in)(value)
        None => value
      }
    None =>
      match (self.type_value, value) {
        (Any, _) => value
        (String, Undefined) => Value(Json::string("undefined"))
        (String, Value(item)) => Value(Json::string(js_string(item)))
        (Boolean, _) => Value(Json::boolean(js_truthy(value)))
        (Number, _) => Value(Json::number(js_number(value)))
        (Array, Value(Json::String(_))) | (Object, Value(Json::String(_))) =>
          value
        (Array, Undefined) | (Object, Undefined) => Undefined
        (Array, Value(item)) | (Object, Value(item)) =>
          Value(Json::string(item.stringify()))
      }
  }
}

///|
fn Variable::cast_out(self : Variable, value : VariableValue) -> VariableValue {
  match self.custom_type {
    Some(name) =>
      match custom_variable_types.get(name) {
        Some(converter) => (converter.convert_out)(value)
        None => value
      }
    None =>
      match (self.type_value, value) {
        (Any, _) => value
        (String, Undefined) => Value(Json::string("undefined"))
        (String, Value(item)) => Value(Json::string(js_string(item)))
        (Boolean, _) => Value(Json::boolean(js_truthy(value)))
        (Number, _) => Value(Json::number(js_number(value)))
        (Array, Value(Json::String(text))) => parse_container(text, true)
        (Object, Value(Json::String(text))) => parse_container(text, false)
        (Array, _) | (Object, _) => Undefined
      }
  }
}

///|
fn parse_container(text : String, array : Bool) -> VariableValue {
  try {
    let parsed = @json.parse(text)
    match (array, parsed) {
      (true, Json::Array(_)) | (false, Json::Object(_)) => Value(parsed)
      _ => Undefined
    }
  } catch {
    _ => Undefined
  }
}

///|
pub fn Variable::to_string(self : Variable) -> String {
  match self.get() {
    Undefined => ""
    Value(Json::Null) => "null"
    Value(item) => js_string(item)
  }
}

///|
/// Changes type and recasts the existing data unless no_cast is requested.
pub fn Variable::value_type(
  self : Variable,
  name? : String,
  no_cast~ : Bool = false,
) -> String {
  match name {
    None => self.type_name()
    Some(text) => {
      let lowered = text.to_lower()
      match VariableType::parse(text) {
        None =>
          if is_registered_variable_type(lowered) {
            self.custom_type = Some(lowered)
            self.type_value = Any
            if !no_cast && self.provider is None {
              let old = self.get()
              self.set(old)
            }
            lowered
          } else {
            self.type_name()
          }
        Some(new_type) => {
          self.custom_type = None
          self.type_value = new_type
          if !no_cast && self.provider is None {
            let old = self.get()
            self.set(old)
          }
          new_type.name()
        }
      }
    }
  }
}

///|
/// Updates only fields present in the definition; key never changes here.
pub fn Variable::update(self : Variable, definition : Json?) -> Unit {
  match definition {
    Some(Json::Object(members)) => {
      match members.get("type") {
        Some(Json::String(name)) => {
          let has_value = members.contains("value")
          let _ = self.value_type(name~, no_cast=has_value)
        }
        _ => ()
      }
      if members.contains("value") {
        // Keep an explicit null raw for number-typed definitions so a
        // document round trip stays stable; `get()` still coerces it to 0.
        match (self.type_value, members.get("value")) {
          (Number, Some(Json::Null)) => self.raw_value = Value(Json::null())
          _ => self.set(json_to_value(members.get("value")))
        }
      }
      if members.contains("system") {
        self.system_value = members.get("system")
      }
      if members.contains("secret") {
        self.secret_value = members.get("secret")
      }
      if members.contains("disabled") {
        self.disabled_value = members.get("disabled")
        self.property.set_disabled(self.disabled())
      }
      match members.get("description") {
        Some(Json::String(text)) => self.property.describe(text)
        Some(Json::Object(description)) => {
          let content = match description.get("content") {
            Some(Json::String(text)) => text
            _ => ""
          }
          let mime = match description.get("type") {
            Some(Json::String(text)) => text
            _ => "text/plain"
          }
          self.property.describe(content, type_=mime)
        }
        _ => ()
      }
      if members.contains("source") {
        self.source_value = members.get("source")
      }
    }
    _ => ()
  }
}

///|
pub fn Variable::to_json(self : Variable) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(k, v) {
        if !["key", "value", "type", "system", "secret", "disabled", "source"].contains(
            k,
          ) {
          fields.set(k, v)
        }
      })
    _ => ()
  }
  match self.key_value {
    Some(value) => fields.set("key", value)
    None => ()
  }
  fields.set("type", Json::string(self.type_name()))
  match self.provider {
    Some(_) => fields.set("value", Json::object({}))
    None =>
      match self.raw_value {
        Value(Json::Number(value, ..)) if value != value =>
          fields.set("value", Json::null())
        Value(value) => fields.set("value", value)
        Undefined => ()
      }
  }
  match self.system_value {
    Some(value) => fields.set("system", value)
    None => ()
  }
  match self.secret_value {
    Some(value) => fields.set("secret", value)
    None => ()
  }
  match self.disabled_value {
    Some(value) => fields.set("disabled", value)
    None => ()
  }
  match self.source_value {
    Some(value) => fields.set("source", value)
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.VariableSource for Variable with fn variable_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.VariableSource for Variable with fn variable_lookup(
  self,
  key,
) {
  match self.key_string() {
    Some(name) => if name == key { value_to_json(self.get()) } else { None }
    None => None
  }
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_lookup(self, key) {
  match key {
    "key" => self.key_value
    "type" => Some(Json::string(self.type_name()))
    "value" => value_to_json(self.raw_value)
    "system" => self.system_value
    "secret" => self.secret_value
    "disabled" => self.disabled_value
    "source" => self.source_value
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Variable with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for Variable with fn item_index_value(self, key) {
  match key {
    "key" => self.key_string()
    _ => @property.PropertyItem::item_index_value(self.property, key)
  }
}

///|
pub impl @property.PropertyItem for Variable with fn item_value(self) {
  match self.get() {
    Value(value) => value
    Undefined => Json::null()
  }
}

///|
pub impl @property.PropertyItem for Variable with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Variable with fn item_disabled(self) {
  self.disabled()
}

///|
pub impl @property.PropertyItem for Variable with fn item_supports_update(_self) {
  true
}

///|
pub impl @property.PropertyItem for Variable with fn item_update(self, source) {
  self.update(Some(source.to_json()))
}

///|
/// Resolves the current full Variable model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Variable::to_object_resolved(
  self : Variable,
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
pub fn Variable::find_substitutions(self : Variable) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
