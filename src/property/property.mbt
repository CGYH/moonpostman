///|
/// Errors raised by property construction and resolution.
pub suberror PropertyError {
  VariablesUnresolvable
  IdSourceRequired
}

///|
/// A standalone property with identity, description, disable flag and extra
/// fields. The reference class is dynamic; here extras are explicit and are
/// only used for own fields added after construction.
pub struct Property {
  uid : Int32
  base : PropertyBase
  mut id_value : String?
  mut name_value : String?
  mut disabled_value : Bool?
  mut description_value : Description?
  extra : Map[String, Json]
  mut variables_ref : &VariableSource?
  mut variable_definitions : Array[Json]?
}

///|
pub fn Property::empty() -> Property {
  {
    uid: next_uid(),
    base: PropertyBase::empty(),
    id_value: None,
    name_value: None,
    disabled_value: None,
    description_value: None,
    extra: Map([]),
    variables_ref: None,
    variable_definitions: None,
  }
}

///|
/// Builds a property from a definition without requesting a generated id.
pub fn Property::new(definition : Json?) -> Property {
  let property = Property::empty()
  property.initialize(definition, false, None) catch {
    PropertyError::IdSourceRequired => ()
    PropertyError::VariablesUnresolvable => ()
  }
  property
}

///|
/// Builds a property, optionally generating an id when no id source exists.
pub fn Property::new_with_options(
  definition : Json?,
  requires_id : Bool,
  id_source : IdSource?,
) -> Property raise PropertyError {
  let property = Property::empty()
  property.initialize(definition, requires_id, id_source)
  property
}

///|
fn Property::initialize(
  self : Property,
  definition : Json?,
  requires_id : Bool,
  id_source : IdSource?,
) -> Unit raise PropertyError {
  self.base.apply_definition(definition)
  let source = property_source(definition)
  let mut id : String? = match source {
    Some(Json::Object(members)) =>
      match members.get("id") {
        Some(value) => nonempty_string(value)
        None => None
      }
    _ => None
  }
  if id is None {
    match self.base.meta_map.get("postman_id") {
      Some(value) => id = nonempty_string(value)
      None => ()
    }
  }
  if id is None && requires_id {
    match id_source {
      Some(generator) => id = Some(generator.next())
      None => raise PropertyError::IdSourceRequired
    }
  }
  self.id_value = id
  match source {
    Some(Json::Object(members)) =>
      self.name_value = match members.get("name") {
        Some(value) => nonempty_string(value)
        None => None
      }
    _ => ()
  }
  match definition {
    Some(root) =>
      if json_object_has(root, "disabled") {
        match json_object_get(root, "disabled") {
          Some(value) => self.disabled_value = Some(json_truthy(value))
          None => ()
        }
      }
    None => ()
  }
  match source {
    Some(definition_source) =>
      if json_object_has(definition_source, "description") {
        self.description_value = Some(
          Description::new(json_object_get(definition_source, "description")),
        )
      }
    None => ()
  }
  match definition {
    Some(Json::Object(members)) => {
      members.each(fn(key, value) {
        let is_variable_array = key == "variable" && value is Json::Array(_)
        if !property_reserved_field(key) &&
          !property_is_meta(key) &&
          key != "info" &&
          !is_variable_array {
          self.extra.set(key, value)
        }
      })
      match members.get("variable") {
        Some(Json::Array(items)) => {
          let variables : Array[VariableEntry] = []
          for item in items {
            match item {
              Json::Object(definition) => {
                let key = match definition.get("key") {
                  Some(Json::String(text)) => text
                  _ => continue
                }
                let value = definition.get("value").unwrap_or(Json::null())
                let disabled = match definition.get("disabled") {
                  Some(value) => json_truthy(value)
                  None => false
                }
                variables.push(VariableEntry::new(key, value, disabled~))
              }
              _ => ()
            }
          }
          self.variable_definitions = Some(items)
          self.variables_ref = Some(VariableSnapshot::new(variables))
        }
        _ => ()
      }
    }
    _ => ()
  }
}

///|
/// Returns the source object used for id, name and description: `info` when it
/// is an object, otherwise the definition itself.
fn property_source(definition : Json?) -> Json? {
  match definition {
    None => None
    Some(value) => Some(definition_info_or_self(value))
  }
}

///|
/// Returns the non-empty string form of `value`. Empty strings count as absent,
/// matching the reference constructor.
fn nonempty_string(value : Json) -> String? {
  match json_string_value(value) {
    Some(text) => if text.length() > 0 { Some(text) } else { None }
    None => None
  }
}

///|
pub fn Property::id(self : Property) -> String? {
  self.id_value
}

///|
/// Associates a typed identity with its source metadata and prevents duplicate
/// serialization through the generic underscore object.
pub fn Property::adopt_meta_id(self : Property) -> Unit {
  match self.base.meta_map.get("postman_id") {
    Some(value) if self.id_value == nonempty_string(value) =>
      self.base.remove_meta("postman_id")
    _ => ()
  }
}

///|
/// Removes a metadata field when a subtype exposes its own typed projection.
pub fn Property::remove_meta(self : Property, key : String) -> Unit {
  self.base.remove_meta(key)
}

///|
pub fn Property::set_id(self : Property, id : String?) -> Unit {
  self.id_value = id
}

///|
pub fn Property::set_name(self : Property, name : String?) -> Unit {
  self.name_value = name
}

///|
pub fn Property::name(self : Property) -> String? {
  self.name_value
}

///|
/// Returns the disable flag, distinguishing "absent" (None) from an explicit
/// false value.
pub fn Property::disabled(self : Property) -> Bool? {
  self.disabled_value
}

///|
pub fn Property::is_disabled(self : Property) -> Bool {
  match self.disabled_value {
    Some(value) => value
    None => false
  }
}

///|
pub fn Property::set_disabled(self : Property, value : Bool) -> Unit {
  self.disabled_value = Some(value)
}

///|
/// Sets the description content, reusing the existing description value.
pub fn Property::describe(
  self : Property,
  content : String,
  type_? : String,
) -> Unit {
  match self.description_value {
    Some(description) => description.update(content, type_?)
    None => {
      let description = Description::empty()
      description.update(content, type_?)
      self.description_value = Some(description)
    }
  }
}

///|
/// Sets or updates the description from a JSON string or `{content,type}`
/// definition, matching the reference `describe(content, type)` input.
pub fn Property::describe_json(
  self : Property,
  definition : Json,
  type_? : String,
) -> Unit {
  match self.description_value {
    Some(description) => description.update_json(definition, type_?)
    None => {
      let description = Description::empty()
      description.update_json(definition, type_?)
      self.description_value = Some(description)
    }
  }
}

///|
pub fn Property::description_content(self : Property) -> String? {
  match self.description_value {
    Some(description) =>
      match description.content_value {
        Some(Json::String(text)) => Some(text)
        _ => None
      }
    None => None
  }
}

///|
/// Returns the raw description content JSON, including explicit non-string
/// values and `null` from external documents.
pub fn Property::description_content_json(self : Property) -> Json? {
  match self.description_value {
    Some(description) => description.content_value
    None => None
  }
}

///|
pub fn Property::description_type(self : Property) -> String? {
  match self.description_value {
    Some(description) => description.mime_type
    None => None
  }
}

///|
pub fn Property::description_json(self : Property) -> Json? {
  match self.description_value {
    Some(description) => Some(description.to_json())
    None => None
  }
}

///|
/// Retains fields not consumed by a typed subtype, without changing reserved
/// property identity or metadata.
pub fn Property::retain_fields(
  self : Property,
  definition : Json,
  known_fields : Array[String],
) -> Unit {
  match definition {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !known_fields.contains(key) {
          ignore(self.set_field(key, clone_json(value)))
        }
      })
    _ => ()
  }
}

///|
/// Adds or replaces an own field. Reserved property names are rejected because
/// they are represented by typed fields.
pub fn Property::set_field(self : Property, key : String, value : Json) -> Bool {
  if property_reserved_field(key) {
    return false
  }
  self.extra.set(key, value)
  true
}

///|
fn property_reserved_field(key : String) -> Bool {
  key == "id" ||
  key == "name" ||
  key == "disabled" ||
  key == "description" ||
  key == "_"
}

///|
pub fn Property::field(self : Property, key : String) -> Json? {
  match key {
    "id" =>
      match self.id_value {
        Some(value) => Some(Json::string(value))
        None => None
      }
    "name" =>
      match self.name_value {
        Some(value) => Some(Json::string(value))
        None => None
      }
    "disabled" =>
      match self.disabled_value {
        Some(value) => Some(Json::boolean(value))
        None => None
      }
    "description" =>
      match self.description_value {
        Some(description) => Some(description.to_json())
        None => None
      }
    "variable" =>
      match self.variable_definitions {
        Some(items) => Some(Json::array(items))
        None => self.extra.get(key)
      }
    "_" => {
      let meta : Map[String, Json] = Map([])
      self.base.meta_map.each(fn(name, value) {
        meta.set(name, clone_json(value))
      })
      if meta.length() > 0 {
        Some(Json::object(meta))
      } else {
        None
      }
    }
    _ => self.extra.get(key)
  }
}

///|
/// Attaches the variable source used by `to_object_resolved`.
pub fn Property::set_variables(
  self : Property,
  variables : &VariableSource,
) -> Unit {
  self.variables_ref = Some(variables)
}

///|
pub fn Property::variables(self : Property) -> &VariableSource? {
  self.variables_ref
}

///|
/// Serialises the property: known fields first, then extra fields, then `_`
/// metadata. Extras cannot shadow reserved names.
pub fn Property::to_json(self : Property) -> Json {
  let fields : Array[JsonField] = []
  if self.base.meta_map.length() > 0 {
    let meta : Map[String, Json] = Map([])
    self.base.meta_map.each(fn(key, value) { meta.set(key, clone_json(value)) })
    fields.push(JsonField::new("_", Some(Json::object(meta))))
  }
  match self.id_value {
    Some(value) => fields.push(JsonField::new("id", Some(Json::string(value))))
    None => ()
  }
  match self.name_value {
    Some(value) =>
      fields.push(JsonField::new("name", Some(Json::string(value))))
    None => ()
  }
  match self.disabled_value {
    Some(value) =>
      fields.push(JsonField::new("disabled", Some(Json::boolean(value))))
    None => ()
  }
  match self.description_value {
    Some(description) =>
      fields.push(JsonField::new("description", Some(description.to_json())))
    None => ()
  }
  self.extra.each(fn(key, value) {
    if !property_reserved_field(key) {
      fields.push(JsonField::new(key, Some(value)))
    }
  })
  match self.variable_definitions {
    Some(items) =>
      fields.push(JsonField::new("variable", Some(Json::array(items))))
    None => ()
  }
  PropertyBase::serialize_fields(fields)
}

///|
pub fn Property::find_substitutions(self : Property) -> Array[String] {
  find_substitutions(self.to_json())
}

///|
/// Resolves this property's own fields with variables from `scope` (or from
/// this property) and its parent chain. Raises when no variable source exists.
pub fn Property::to_object_resolved(
  self : Property,
  scope? : &PropertyOwner,
  overrides~ : Array[&VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : DynamicVariables,
) -> Json raise PropertyError {
  to_object_resolved_json(
    self.to_json(),
    self,
    scope?,
    overrides~,
    ignore_own_variables~,
    dynamics?,
  )
}

///|
/// Shared current-object resolution: strips a top-level `variable` array,
/// then resolves via the given owner/ancestor chain, explicit scope, overrides
/// and default dynamic variables. Composite model types pass their full
/// current `to_json()` here so edited child objects are visible.
pub fn to_object_resolved_json(
  reference_input : Json,
  owner : &PropertyOwner,
  scope? : &PropertyOwner,
  overrides~ : Array[&VariableSource] = [],
  ignore_own_variables~ : Bool = false,
  dynamics? : DynamicVariables,
) -> Json raise PropertyError {
  let reference = match reference_input {
    Json::Object(members) => {
      // Never remove the caller's own variable definitions from its map.
      let fields : Map[String, Json] = Map([])
      members.each(fn(key, value) {
        if !(key == "variable" && value is Json::Array(_)) {
          fields.set(key, value)
        }
      })
      Json::object(fields)
    }
    other => other
  }
  if ignore_own_variables {
    return replace_substitutions_in(reference, overrides, dynamics?)
  }
  let start : &PropertyOwner = match scope {
    Some(value) => value
    None => owner
  }
  let mut found : &VariableSource? = None
  let mut found_owner : &PropertyOwner? = None
  let mut cursor : &PropertyOwner? = Some(start)
  while true {
    match cursor {
      None => break
      Some(owner) =>
        match owner.owner_variables() {
          Some(source) => {
            found = Some(source)
            found_owner = Some(owner)
            break
          }
          None => cursor = owner.owner_raw_parent()
        }
    }
  }
  let primary = match found {
    Some(source) => source
    None => raise PropertyError::VariablesUnresolvable
  }
  let sources : Array[&VariableSource] = []
  sources.push(primary)
  let mut ancestor = match found_owner {
    Some(owner) => owner.owner_raw_parent()
    None => None
  }
  while true {
    match ancestor {
      None => break
      Some(owner) => {
        match owner.owner_variables() {
          Some(source) =>
            if !source_list_contains(sources, source) {
              sources.push(source)
            }
          None => ()
        }
        ancestor = owner.owner_raw_parent()
      }
    }
  }
  for override_source in overrides {
    if !source_list_contains(sources, override_source) {
      sources.push(override_source)
    }
  }
  replace_substitutions_in(reference, sources, dynamics?)
}

///|
fn source_list_contains(
  sources : Array[&VariableSource],
  candidate : &VariableSource,
) -> Bool {
  for source in sources {
    if source.variable_uid() == candidate.variable_uid() {
      return true
    }
  }
  false
}

///|
pub fn Property::meta(
  self : Property,
  keys? : Array[String],
) -> Map[String, Json] {
  self.base.meta(keys?)
}

///|
pub fn Property::set_parent(self : Property, parent : &PropertyOwner) -> Unit {
  self.base.set_parent(parent)
}

///|
pub fn Property::clear_parent(self : Property) -> Unit {
  self.base.clear_parent()
}

///|
pub fn Property::raw_parent(self : Property) -> &PropertyOwner? {
  self.base.parent_ref
}

///|
pub fn Property::parent(self : Property) -> &PropertyOwner? {
  owner_parent(self)
}

///|
pub fn Property::for_each_parent(
  self : Property,
  iterator : (&PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  owner_for_each_parent(self, iterator, with_root~)
}

///|
/// Looks up `key` starting with this property itself, then walking its parents.
pub fn Property::find_in_parents(self : Property, key : String) -> Json? {
  owner_find_in_parents(self, key)
}

///|
/// Like `find_in_parents`, but with an explicit stopping predicate.
pub fn Property::find_in_parents_with(
  self : Property,
  key : String,
  predicate : (&PropertyOwner) -> Bool,
) -> Json? {
  owner_find_in_parents_with(self, key, predicate)
}

///|
/// Returns the nearest owner, starting with this property itself, accepted by
/// `predicate`.
pub fn Property::find_parent_containing(
  self : Property,
  predicate : (&PropertyOwner) -> Bool,
) -> &PropertyOwner? {
  owner_find_parent_containing(self, predicate)
}

///|
/// Returns the nearest owner, starting with this property itself, whose `key`
/// field is truthy.
pub fn Property::find_parent_containing_key(
  self : Property,
  key : String,
) -> &PropertyOwner? {
  owner_find_parent_containing_key(self, key)
}

///|
pub impl PropertyOwner for Property with fn owner_event_listeners(_self, _name) {
  []
}

///|
pub impl PropertyOwner for Property with fn owner_uid(self) {
  self.uid
}

///|
pub impl PropertyOwner for Property with fn owner_raw_parent(self) {
  self.base.parent_ref
}

///|
pub impl PropertyOwner for Property with fn owner_set_parent(self, parent) {
  self.base.parent_ref = parent
}

///|
pub impl PropertyOwner for Property with fn owner_is_list(_self) {
  false
}

///|
pub impl PropertyOwner for Property with fn owner_lookup(self, key) {
  self.field(key)
}

///|
pub impl PropertyOwner for Property with fn owner_variables(self) {
  self.variables_ref
}

///|
pub impl PropertyOwner for Property with fn owner_remove_member(_self, _member) -> Unit {

}
