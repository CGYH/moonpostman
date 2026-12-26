///|
pub struct Collection {
  group : ItemGroup
  mut variables_value : @variable.VariableList
  mut version_value : Version?
  mut info_name_raw : String?
  info_extra : Map[String, Json]
  root_meta : Map[String, Json]
  priv info_version_null : Bool
  priv info_description_null : Bool
}

///|
fn collection_info_null(definition : Json, key : String) -> Bool {
  match definition {
    Json::Object(fields) =>
      match fields.get("info") {
        Some(Json::Object(info)) => info.get(key) == Some(Json::null())
        _ => false
      }
    _ => false
  }
}

///|
pub fn Collection::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> Collection {
  let collection = {
    group: ItemGroup::new(definition, id_source?),
    variables_value: @variable.VariableList::new(),
    version_value: None,
    info_name_raw: None,
    info_extra: Map([]),
    root_meta: Map([]),
    info_version_null: collection_info_null(definition, "version"),
    info_description_null: collection_info_null(definition, "description"),
  }
  collection.group.property.adopt_meta_id()
  collection.info_name_raw = match definition {
    Json::Object(fields) =>
      match fields.get("info") {
        Some(Json::Object(info)) =>
          match info.get("name") {
            Some(Json::String(name)) => Some(name)
            _ => None
          }
        _ => None
      }
    _ => None
  }
  collection.variables_value = match definition {
    Json::Object(members) =>
      match members.get("variable") {
        Some(Json::Array(values)) =>
          @variable.VariableList::new(parent=collection, values~)
        _ => @variable.VariableList::new(parent=collection)
      }
    _ => @variable.VariableList::new(parent=collection)
  }
  collection.version_value = match definition {
    Json::Object(members) =>
      match members.get("info") {
        Some(Json::Object(info)) =>
          match info.get("version") {
            Some(value) if @property.json_truthy(value) =>
              Some(Version::new(value))
            _ => None
          }
        _ => None
      }
    _ => None
  }
  match definition {
    Json::Object(members) =>
      match members.get("info") {
        Some(Json::Object(info)) =>
          info.each(fn(key, value) {
            if key != "id" &&
              key != "_postman_id" &&
              key != "name" &&
              key != "version" &&
              key != "description" &&
              key != "schema" {
              collection.info_extra.set(key, value)
            }
          })
        _ => ()
      }
    _ => ()
  }
  match definition {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if @property.property_is_meta(key) || key == "_" {
          collection.root_meta.set(key, @property.clone_json(value))
        }
      })
    _ => ()
  }
  @property.PropertyOwner::owner_set_parent(collection.group, None)
  collection.group.entries_value.set_parent(collection)
  @property.PropertyOwner::owner_set_parent(
    collection.group.events_value,
    Some(collection),
  )
  match collection.group.auth_value {
    Some(auth) =>
      @property.PropertyOwner::owner_set_parent(auth, Some(collection))
    None => ()
  }
  collection
}

///|
pub fn Collection::items(
  self : Collection,
) -> @property.PropertyList[GroupEntry] {
  self.group.entries()
}

///|
pub fn Collection::add_definition(self : Collection, definition : Json) -> Unit {
  self.group.add_definition(definition)
}

///|
pub fn Collection::add_entry(self : Collection, entry : GroupEntry) -> Unit {
  self.group.add_entry(entry)
}

///|
pub fn Collection::for_each_item(
  self : Collection,
  callback : (Item) -> Unit,
) -> Unit {
  self.group.for_each_item(callback)
}

///|
pub fn Collection::for_each_item_with_parent(
  self : Collection,
  callback : (Item, ItemGroup) -> Bool,
) -> Unit {
  self.group.for_each_item_with_parent(callback)
}

///|
pub fn Collection::for_each_item_group(
  self : Collection,
  callback : (ItemGroup) -> Unit,
) -> Unit {
  self.group.for_each_item_group(callback)
}

///|
pub fn Collection::for_each_item_group_with_parent(
  self : Collection,
  callback : (ItemGroup, ItemGroup) -> Unit,
) -> Unit {
  self.group.for_each_item_group_with_parent(callback)
}

///|
pub fn Collection::one_deep(
  self : Collection,
  id_or_name : String,
) -> GroupEntry? {
  self.group.one_deep(id_or_name)
}

///|
pub fn Collection::variables(self : Collection) -> @variable.VariableList {
  self.variables_value
}

///|
pub fn Collection::sync_variables_from(
  self : Collection,
  values : Map[String, Json],
  track~ : Bool = false,
) -> @variable.SyncOperations? {
  self.variables_value.sync_from_object(values, track~)
}

///|
pub fn Collection::sync_variables_to(
  self : Collection,
  target? : Map[String, Json],
) -> Map[String, Json] {
  self.variables_value.sync_to_object(target?)
}

///|
pub fn Collection::events(self : Collection) -> EventList {
  self.group.events()
}

///|
pub fn Collection::auth(self : Collection) -> RequestAuth? {
  self.group.auth()
}

///|
pub fn Collection::id(self : Collection) -> String? {
  self.group.id()
}

///|
pub fn Collection::name(self : Collection) -> String? {
  self.group.name()
}

///|
pub fn Collection::version(self : Collection) -> Version? {
  self.version_value
}

///|
pub fn Collection::get_protocol_profile_behavior(
  self : Collection,
) -> Map[String, Json] {
  self.group.get_protocol_profile_behavior()
}

///|
pub fn Collection::get_protocol_profile_behavior_resolved(
  self : Collection,
) -> Map[String, Json] {
  self.group.get_protocol_profile_behavior_resolved()
}

///|
pub fn Collection::set_protocol_profile_behavior(
  self : Collection,
  key : String,
  value : Json,
) -> Collection {
  let _ = self.group.set_protocol_profile_behavior(key, value)
  self
}

///|
pub fn Collection::unset_protocol_profile_behavior(
  self : Collection,
  key : String,
) -> Collection {
  let _ = self.group.unset_protocol_profile_behavior(key)
  self
}

///|
pub fn Collection::authorize_requests_using(
  self : Collection,
  name : String?,
  definition? : Json,
) -> Unit {
  self.group.authorize_requests_using(name, definition?)
}

///|
pub fn Collection::to_json(self : Collection) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.group.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key != "id" &&
          key != "name" &&
          key != "description" &&
          key != "version" &&
          key != "_" {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  let info : Map[String, Json] = Map([])
  match self.group.id() {
    Some(id) => info.set("_postman_id", Json::string(id))
    None => ()
  }
  match self.info_name_raw {
    Some(name) => info.set("name", Json::string(name))
    None =>
      match self.group.name() {
        Some(name) => info.set("name", Json::string(name))
        None => ()
      }
  }
  match self.version_value {
    Some(version) => info.set("version", version.to_json())
    None => ()
  }
  match self.group.property.description_json() {
    Some(description) => info.set("description", description)
    None => ()
  }
  self.info_extra.each(fn(key, value) { info.set(key, value) })
  info.set(
    "schema",
    Json::string(
      "https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
    ),
  )
  fields.set("info", Json::object(info))
  fields.set("variable", self.variables_value.to_json())
  Json::object(fields)
}

///|
pub fn Collection::to_document_json(self : Collection) -> Json {
  let result = self.to_json()
  match (result, self.group.property.field("auth")) {
    (Json::Object(fields), Some(Json::Null)) if self.group.auth_value is None =>
      fields.set("auth", Json::null())
    _ => ()
  }
  match result {
    Json::Object(fields) =>
      match fields.get("item") {
        Some(Json::Array(_)) => {
          let preserved = self.group.entries_value
            .all()
            .map(fn(entry) {
              match entry {
                RequestItem(item) => item.to_document_json()
                GroupItem(group) => group.to_document_json()
              }
            })
          fields.set("item", Json::array(preserved))
        }
        _ => ()
      }
    _ => ()
  }
  // Retain explicit document nulls while allowing a subsequent model edit
  // to replace them. The SDK view continues to use its normalized fields.
  if result is Json::Object(fields) &&
    fields.get("info") is Some(Json::Object(info)) {
    if self.info_version_null && self.version_value is None {
      info.set("version", Json::null())
    }
    if self.info_description_null &&
      self.group.property.description_json() == Some(Json::object({})) {
      info.set("description", Json::null())
    }
  }
  // Root-level `_` fields are document extensions; the SDK-style `to_json`
  // view omits them, while the document-preserving view must keep them.
  match result {
    Json::Object(fields) =>
      self.root_meta.each(fn(key, value) {
        fields.set(key, @property.clone_json(value))
      })
    _ => ()
  }
  result
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.group)
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_raw_parent(_self) {
  None
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.group, parent)
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_lookup(self, key) {
  match key {
    "variable" => Some(self.variables_value.to_json())
    "version" => self.version_value.map(fn(version) { version.to_json() })
    _ => @property.PropertyOwner::owner_lookup(self.group, key)
  }
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_variables(self) {
  Some(self.variables_value)
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_event_listeners(
  self,
  name,
) {
  @property.PropertyOwner::owner_event_listeners(self.group, name)
}

///|
pub impl @property.PropertyOwner for Collection with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.group, target)
}

///|
/// Resolves the current full Collection model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Collection::to_object_resolved(
  self : Collection,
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
pub fn Collection::find_substitutions(self : Collection) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
