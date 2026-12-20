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
  }
  match parent {
    Some(owner) => auth.property.set_parent(owner)
    None => ()
  }
  match definition {
    Json::Object(members) => {
      match members.get("type") {
        Some(Json::String(name)) => auth.select(name)
        _ => ()
      }
      members.each(fn(name, value) {
        if name != "type" &&
          (
            StandardAuthType::parse(name) is Some(_) ||
            Some(name) == auth.selected_type
          ) {
          auth.update(value, type_=name)
        }
      })
    }
    _ => ()
  }
  auth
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
) -> @variable.VariableList {
  match self.definitions.get(name) {
    Some(parameters) => parameters
    None => {
      let parameters = @variable.VariableList::new(parent=self)
      self.definitions.set(name, parameters)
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
    None => ()
  }
}

///|
pub fn RequestAuth::to_json(self : RequestAuth) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key != "type" &&
          (self.definitions.get(key) is None || value is Json::Object(_)) {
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
      None => @property.PropertyOwner::owner_lookup(self.property, key)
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
