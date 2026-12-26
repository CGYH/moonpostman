///|
pub(all) enum StandardAuthType {
  NoAuth
  Basic
  Bearer
  Digest
  OAuth1
  OAuth2
  Hawk
  AwsV4
  Ntlm
  ApiKey
  EdgeGrid
}

///|
pub fn StandardAuthType::name(self : StandardAuthType) -> String {
  match self {
    NoAuth => "noauth"
    Basic => "basic"
    Bearer => "bearer"
    Digest => "digest"
    OAuth1 => "oauth1"
    OAuth2 => "oauth2"
    Hawk => "hawk"
    AwsV4 => "awsv4"
    Ntlm => "ntlm"
    ApiKey => "apikey"
    EdgeGrid => "edgegrid"
  }
}

///|
pub fn StandardAuthType::parse(text : String) -> StandardAuthType? {
  match text {
    "noauth" => Some(NoAuth)
    "basic" => Some(Basic)
    "bearer" => Some(Bearer)
    "digest" => Some(Digest)
    "oauth1" => Some(OAuth1)
    "oauth2" => Some(OAuth2)
    "hawk" => Some(Hawk)
    "awsv4" => Some(AwsV4)
    "ntlm" => Some(Ntlm)
    "apikey" => Some(ApiKey)
    "edgegrid" => Some(EdgeGrid)
    _ => None
  }
}

///|
pub struct RequestAuth {
  property : @property.Property
  mut selected_type : String?
  definitions : Map[String, @variable.VariableList]
  slot_names : Map[String, Bool]
}

///|
pub fn RequestAuth::new(
  definition : Json,
  parent? : &@property.PropertyOwner,
) -> RequestAuth {
  let auth = {
    property: @property.Property::new(Some(definition)),
    selected_type: None,
    definitions: Map([]),
    slot_names: Map([]),
  }
  match parent {
    Some(owner) => auth.property.set_parent(owner)
    None => ()
  }
  match definition {
    Json::Object(members) => {
      match members.get("type") {
        Some(Json::String(name)) if RequestAuth::is_valid_type(name) =>
          auth.selected_type = Some(name)
        _ => ()
      }
      members.each(fn(name, value) {
        if name != "type" &&
          (
            auth.selected_type == Some(name) ||
            looks_like_auth_slot(name, value)
          ) &&
          is_auth_definition(value) {
          sync_auth_parameters(auth.ensure_type(name, hydrate=false), value)
        }
      })
      match auth.selected_type {
        Some(name) => {
          let _ = auth.ensure_type(name, hydrate=false)
        }
        None => ()
      }
    }
    _ => ()
  }
  auth
}

///|
/// Non-standard auth slots support object-valued parameters, just like the
/// upstream SDK. Explicit document extension/metadata names can also hold
/// structured JSON; they stay on the Property base unless selected or otherwise
/// explicitly addressed as an auth slot.
fn looks_like_auth_slot(name : String, value : Json) -> Bool {
  if StandardAuthType::parse(name) is Some(_) {
    return true
  }
  match value {
    Json::Array(items) => {
      if items.length() == 0 {
        return true
      }
      for item in items {
        match item {
          Json::Object(fields) => if !fields.contains("key") { return false }
          _ => return false
        }
      }
      true
    }
    Json::Object(fields) => {
      let mut simple = true
      fields.each(fn(_key, item) {
        match item {
          Json::Object(_) | Json::Array(_) => simple = false
          _ => ()
        }
      })
      simple || !is_auth_metadata_name(name)
    }
    _ => false
  }
}

///|
fn is_auth_metadata_name(name : String) -> Bool {
  name.has_prefix("x-") ||
  name.has_prefix("_") ||
  name == "description" ||
  name == "info" ||
  name == "id" ||
  name == "name" ||
  name == "disabled" ||
  name == "variable"
}

///|
pub fn RequestAuth::empty(parent? : &@property.PropertyOwner) -> RequestAuth {
  RequestAuth::new(Json::object({}), parent?)
}

///|
pub fn RequestAuth::is_valid_type(name : String) -> Bool {
  name != "type"
}

///|
pub fn RequestAuth::selected_type(self : RequestAuth) -> String? {
  self.selected_type
}

///|
pub fn RequestAuth::standard_type(self : RequestAuth) -> StandardAuthType? {
  match self.selected_type {
    Some(name) => StandardAuthType::parse(name)
    None => None
  }
}

///|
pub fn RequestAuth::select(
  self : RequestAuth,
  name : String,
  definition? : Json,
) -> Unit {
  if !RequestAuth::is_valid_type(name) {
    return
  }
  self.selected_type = Some(name)
  let parameters = self.ensure_type(name)
  match definition {
    Some(value) => sync_auth_parameters(parameters, value)
    None => ()
  }
}

///|
pub fn RequestAuth::update(
  self : RequestAuth,
  definition : Json,
  type_? : String,
) -> Unit {
  let name = match type_ {
    Some(value) if value.length() > 0 => Some(value)
    _ => self.selected_type
  }
  match name {
    Some(value) =>
      if RequestAuth::is_valid_type(value) && is_auth_definition(definition) {
        sync_auth_parameters(self.ensure_type(value), definition)
      }
    None => ()
  }
}

///|
fn is_auth_definition(definition : Json) -> Bool {
  match definition {
    Json::Object(_) | Json::Array(_) => true
    _ => false
  }
}

///|
fn RequestAuth::ensure_type(
  self : RequestAuth,
  name : String,
  hydrate~ : Bool = true,
) -> @variable.VariableList {
  let seen = self.slot_names.contains(name)
  self.slot_names.set(name, true)
  match self.definitions.get(name) {
    Some(parameters) => parameters
    None => {
      let parameters = @variable.VariableList::new(parent=self)
      self.definitions.set(name, parameters)
      if hydrate && !seen {
        match self.property.field(name) {
          Some(value) if is_auth_definition(value) =>
            sync_auth_parameters(parameters, value)
          _ => ()
        }
      }
      parameters
    }
  }
}

///|
fn sync_auth_parameters(
  parameters : @variable.VariableList,
  definition : Json,
) -> Unit {
  match definition {
    Json::Object(values) => {
      let _ = parameters.sync_from_object(values, prune=false)
    }
    Json::Array(items) =>
      for item in items {
        match item {
          Json::Object(_) => {
            let key = match item {
              Json::Object(members) =>
                match members.get("key") {
                  Some(Json::String(name)) => Some(name)
                  _ => None
                }
              _ => None
            }
            match key {
              Some(name) => {
                let value = match item {
                  Json::Object(members) =>
                    members.get("value").unwrap_or(Json::null())
                  _ => Json::null()
                }
                match parameters.one_normalized(name) {
                  Some(existing) =>
                    if !existing.disabled() {
                      existing.set(@variable.Value(value))
                    } else {
                      parameters.add_json(item)
                    }
                  None => parameters.add_json(item)
                }
              }
              None => ()
            }
          }
          _ => ()
        }
      }
    _ => ()
  }
}

///|
pub fn RequestAuth::parameters(self : RequestAuth) -> @variable.VariableList? {
  match self.selected_type {
    Some(name) => self.definitions.get(name)
    None => None
  }
}

///|
/// Merges parameters from a VariableList into the selected (or named) auth
/// slot. This is the typed equivalent of the upstream VariableList argument.
pub fn RequestAuth::update_variables(
  self : RequestAuth,
  parameters : @variable.VariableList,
  type_? : String,
) -> Unit {
  let name = match type_ {
    Some(value) if value.length() > 0 => Some(value)
    _ => self.selected_type
  }
  match name {
    Some(value) if RequestAuth::is_valid_type(value) => {
      let target = self.ensure_type(value)
      let copies : Array[@variable.Variable] = []
      for item in parameters.all() {
        copies.push(@variable.Variable::new(Some(item.to_json())))
      }
      target.inner().assimilate_members(copies) catch {
        _ => ()
      }
    }
    _ => ()
  }
}

///|
pub fn RequestAuth::use_variables(
  self : RequestAuth,
  name : String,
  parameters : @variable.VariableList,
) -> Unit {
  if !RequestAuth::is_valid_type(name) {
    return
  }
  self.select(name)
  self.update_variables(parameters, type_=name)
}

///|
pub fn RequestAuth::parameters_of(
  self : RequestAuth,
  name : String,
) -> @variable.VariableList? {
  self.definitions.get(name)
}

///|
pub fn RequestAuth::clear(self : RequestAuth, name : String) -> Unit {
  if !RequestAuth::is_valid_type(name) {
    return
  }
  match self.definitions.get(name) {
    Some(parameters) => {
      parameters.clear()
      if self.selected_type != Some(name) {
        self.definitions.remove(name)
      }
    }
    None =>
      // A caller explicitly clearing an unclassified structured field is
      // addressing it as an auth slot. Suppress the retained source value and
      // prevent it from being restored on a later select/update.
      match self.property.field(name) {
        Some(value) if is_auth_definition(value) &&
          !self.slot_names.contains(name) => self.slot_names.set(name, true)
        _ => ()
      }
  }
}

///|
pub fn RequestAuth::describe(
  self : RequestAuth,
  content : String,
  type_? : String,
) -> Unit {
  self.property.describe(content, type_?)
}

///|
pub fn RequestAuth::describe_json(
  self : RequestAuth,
  definition : Json,
  type_? : String,
) -> Unit {
  self.property.describe_json(definition, type_?)
}

///|
pub fn RequestAuth::meta(
  self : RequestAuth,
  keys? : Array[String],
) -> Map[String, Json] {
  self.property.meta(keys?)
}

///|
pub fn RequestAuth::parent(self : RequestAuth) -> &@property.PropertyOwner? {
  self.property.parent()
}

///|
pub fn RequestAuth::set_parent(
  self : RequestAuth,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.property.set_parent(parent)
}

///|
pub fn RequestAuth::for_each_parent(
  self : RequestAuth,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.property.for_each_parent(iterator, with_root~)
}

///|
pub fn RequestAuth::find_in_parents(self : RequestAuth, key : String) -> Json? {
  self.property.find_in_parents(key)
}

///|
pub fn RequestAuth::find_parent_containing(
  self : RequestAuth,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.property.find_parent_containing(predicate)
}

///|
pub fn RequestAuth::to_json(self : RequestAuth) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key != "type" &&
          key != "_" &&
          !self.slot_names.contains(key) &&
          StandardAuthType::parse(key) is None {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.selected_type {
    Some(name) => fields.set("type", Json::string(name))
    None => ()
  }
  self.definitions.each(fn(name, parameters) {
    fields.set(name, parameters.to_json())
  })
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_lookup(self, key) {
  if key == "type" {
    self.selected_type.map(Json::string)
  } else {
    match self.definitions.get(key) {
      Some(parameters) => Some(parameters.to_json())
      None =>
        if self.slot_names.contains(key) ||
          StandardAuthType::parse(key) is Some(_) {
          None
        } else {
          @property.PropertyOwner::owner_lookup(self.property, key)
        }
    }
  }
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for RequestAuth with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
/// Resolves the current full RequestAuth model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn RequestAuth::to_object_resolved(
  self : RequestAuth,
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
pub fn RequestAuth::find_substitutions(self : RequestAuth) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
