///|
pub struct VariableSetOptions {
  type_name : String?
  secret : Bool?
}

///|
pub fn VariableSetOptions::new(
  type_name? : String,
  secret? : Bool,
) -> VariableSetOptions {
  { type_name, secret, }
}

///|
pub struct VariableScope {
  property : @property.Property
  values : VariableList
  layers : Array[VariableList]
  mut prefix_value : String?
  mut tracking : Bool
  mut mutations : @property.MutationTracker?
}

///|
pub fn VariableScope::new(
  definition? : Json,
  layers? : Array[VariableList],
  id_source? : @property.IdSource,
) -> VariableScope raise @property.PropertyError {
  let source = match id_source {
    Some(value) => value
    None => @property.IdSource::random()
  }
  let property = @property.Property::new_with_options(
    definition,
    true,
    Some(source),
  )
  let values = match definition {
    Some(Json::Array(definitions)) => VariableList::new(values=definitions)
    Some(Json::Object(members)) =>
      match members.get("values") {
        Some(Json::Array(definitions)) => VariableList::new(values=definitions)
        _ => VariableList::new()
      }
    _ => VariableList::new()
  }
  let scope = {
    property,
    values,
    layers: layers.unwrap_or([]),
    prefix_value: None,
    tracking: false,
    mutations: None,
  }
  @property.PropertyOwner::owner_set_parent(scope.values.items, Some(scope))
  match definition {
    Some(Json::Object(members)) => {
      match members.get("prefix") {
        Some(Json::String(prefix)) => scope.prefix_value = Some(prefix)
        _ => ()
      }
      match members.get("mutations") {
        Some(mutations) =>
          scope.mutations = Some(
            @property.MutationTracker::new(Some(mutations)),
          )
        None => ()
      }
    }
    _ => ()
  }
  scope
}

///|
pub fn VariableScope::from_variable_list(
  list : VariableList,
  layers? : Array[VariableList],
) -> VariableScope raise @property.PropertyError {
  let scope = VariableScope::new(
    definition=Json::object({ "values": list.to_json() }),
    layers?,
  )
  scope
}

///|
pub fn VariableScope::id(self : VariableScope) -> String? {
  self.property.id()
}

///|
pub fn VariableScope::name(self : VariableScope) -> String? {
  self.property.name()
}

///|
pub fn VariableScope::prefix(self : VariableScope) -> String? {
  self.prefix_value
}

///|
pub fn VariableScope::values(self : VariableScope) -> VariableList {
  self.values
}

///|
pub fn VariableScope::layers(self : VariableScope) -> Array[VariableList] {
  self.layers.copy()
}

///|
pub fn VariableScope::add_layer(
  self : VariableScope,
  layer : VariableList,
) -> Unit {
  self.layers.push(layer)
}

///|
fn VariableScope::key(self : VariableScope, key : String) -> String {
  self.prefix_value.unwrap_or("") + key
}

///|
pub fn VariableScope::get(self : VariableScope, key : String) -> VariableValue {
  let full_key = self.key(key)
  match self.values.one_normalized(full_key) {
    Some(variable) => if !variable.disabled() { return variable.get() }
    None => ()
  }
  for layer in self.layers {
    match layer.one_normalized(full_key) {
      Some(variable) => if !variable.disabled() { return variable.get() }
      None => ()
    }
  }
  Undefined
}

///|
pub fn VariableScope::has(self : VariableScope, key : String) -> Bool {
  let full_key = self.key(key)
  if self.values.has(full_key) {
    return true
  }
  for layer in self.layers {
    if layer.has(full_key) {
      return true
    }
  }
  false
}

///|
pub fn VariableScope::set(
  self : VariableScope,
  key : String,
  value : VariableValue,
  options? : VariableSetOptions,
) -> Unit {
  let full_key = self.key(key)
  let definition : Map[String, Json] = Map([])
  definition.set("key", Json::string(full_key))
  match value {
    Value(item) => definition.set("value", item)
    Undefined => ()
  }
  match options {
    Some(settings) => {
      match settings.type_name {
        Some(name) => definition.set("type", Json::string(name))
        None => ()
      }
      match settings.secret {
        Some(secret) => definition.set("secret", Json::boolean(secret))
        None => ()
      }
    }
    None => ()
  }
  match self.values.one_normalized(full_key) {
    Some(variable) =>
      if variable.disabled() {
        self.values.add_json(Json::object(definition))
      } else {
        variable.update(Some(Json::object(definition)))
      }
    None => self.values.add_json(Json::object(definition))
  }
  if self.tracking {
    match value {
      Value(item) => {
        let payload : Array[Json] = [Json::string(key), item]
        match options {
          Some(settings) =>
            match settings.secret {
              Some(secret) =>
                payload.push(Json::object({ "secret": Json::boolean(secret) }))
              None => ()
            }
          None => ()
        }
        self.mutations.unwrap().track("set", payload)
      }
      Undefined => ()
    }
  }
}

///|
pub fn VariableScope::unset(self : VariableScope, key : String) -> Unit {
  self.values.remove_enabled(self.key(key))
  if self.tracking {
    self.mutations.unwrap().track("unset", [Json::string(key)])
  }
}

///|
pub fn VariableScope::clear(self : VariableScope) -> Unit {
  if self.tracking {
    for variable in self.values.all() {
      match variable.key_string() {
        Some(key) => self.mutations.unwrap().track("unset", [Json::string(key)])
        None => ()
      }
    }
  }
  self.values.clear()
}

///|
pub fn VariableScope::replace_in(
  self : VariableScope,
  value : Json,
  dynamics? : @property.DynamicVariables,
) -> Json {
  let sources : Array[&@property.VariableSource] = [self.values]
  for layer in self.layers {
    sources.push(layer)
  }
  match value {
    Json::String(_) | Json::Array(_) => {
      let wrapped = @property.replace_substitutions_in(
        Json::object({ "template": value }),
        sources,
        dynamics?,
      )
      match wrapped {
        Json::Object(fields) => fields.get("template").unwrap_or(value)
        _ => value
      }
    }
    _ => @property.replace_substitutions_in(value, sources, dynamics?)
  }
}

///|
pub fn VariableScope::replace_text(
  self : VariableScope,
  text : String,
  dynamics? : @property.DynamicVariables,
) -> String {
  let sources : Array[&@property.VariableSource] = [self.values]
  for layer in self.layers {
    sources.push(layer)
  }
  @property.replace_substitutions(text, sources, dynamics?)
}

///|
pub fn VariableScope::to_object(
  self : VariableScope,
  exclude_disabled~ : Bool = false,
  case_sensitive~ : Bool = false,
) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  let mut index = self.layers.length() - 1
  while index >= 0 {
    self.layers[index]
    .to_object(exclude_disabled~, case_sensitive~)
    .each(fn(key, value) { result.set(key, value) })
    index -= 1
  }
  self.values
  .to_object(exclude_disabled~, case_sensitive~)
  .each(fn(key, value) { result.set(key, value) })
  result
}

///|
pub fn VariableScope::sync_variables_from(
  self : VariableScope,
  values : Map[String, Json],
  track~ : Bool = false,
) -> SyncOperations? {
  self.values.sync_from_object(values, track~)
}

///|
pub fn VariableScope::sync_variables_to(
  self : VariableScope,
  target? : Map[String, Json],
) -> Map[String, Json] {
  self.values.sync_to_object(target?)
}

///|
pub fn VariableScope::enable_tracking(
  self : VariableScope,
  options? : Json,
) -> Unit {
  if !self.tracking {
    self.tracking = true
    self.mutations = Some(@property.MutationTracker::new(options))
  }
}

///|
pub fn VariableScope::disable_tracking(self : VariableScope) -> Unit {
  self.tracking = false
}

///|
pub fn VariableScope::tracking_enabled(self : VariableScope) -> Bool {
  self.tracking
}

///|
pub fn VariableScope::mutation_tracker(
  self : VariableScope,
) -> @property.MutationTracker? {
  self.mutations
}

///|
pub fn VariableScope::to_json(self : VariableScope) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) { fields.set(key, value) })
    _ => ()
  }
  match self.prefix_value {
    Some(prefix) => fields.set("prefix", Json::string(prefix))
    None => ()
  }
  fields.set("values", self.values.to_json())
  match self.mutations {
    Some(tracker) => fields.set("mutations", tracker.to_json())
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.MutationTarget for VariableScope with fn apply_mutation(
  self,
  instruction,
  mutation,
) {
  let key = mutation.key_string()
  if instruction == "set" {
    let value = match mutation.value {
      Some(item) => Value(item)
      None => Undefined
    }
    let secret = match mutation.metadata {
      Some(Json::Object(fields)) =>
        match fields.get("secret") {
          Some(Json::True) => Some(true)
          Some(Json::False) => Some(false)
          _ => None
        }
      _ => None
    }
    self.set(key, value, options=VariableSetOptions::new(secret?))
  } else if instruction == "unset" {
    self.unset(key)
  }
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_raw_parent(
  self,
) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_lookup(
  self,
  key,
) {
  match key {
    "values" => Some(self.values.to_json())
    "prefix" =>
      match self.prefix_value {
        Some(prefix) => Some(Json::string(prefix))
        None => None
      }
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_variables(self) {
  Some(self.values)
}

///|
pub impl @property.PropertyOwner for VariableScope with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
/// Resolves the current full VariableScope model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn VariableScope::to_object_resolved(
  self : VariableScope,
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
pub fn VariableScope::find_substitutions(self : VariableScope) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
