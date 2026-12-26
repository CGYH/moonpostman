///|
pub(all) enum GroupEntry {
  RequestItem(Item)
  GroupItem(ItemGroup)
}

///|
pub struct ItemGroup {
  property : @property.Property
  priv sdk_meta : Map[String, Json]
  priv sdk_source : Map[String, Json]
  mut entries_value : @property.PropertyList[GroupEntry]
  mut auth_value : RequestAuth?
  mut events_value : EventList
  mut protocol_profile_value : Map[String, Json]?
}

///|
pub fn ItemGroup::new(
  definition : Json,
  id_source? : @property.IdSource,
) -> ItemGroup {
  let group = {
    property: @property.Property::new(Some(definition)),
    sdk_meta: sdk_group_meta(definition),
    sdk_source: sdk_group_source(definition),
    entries_value: @property.PropertyList::new(
      options=@property.ListOptions::new(index_key="id"),
    ),
    auth_value: None,
    events_value: EventList::new(),
    protocol_profile_value: None,
  }
  ensure_generated_id(group.property, id_source?)
  match definition {
    Json::Object(members) => {
      match members.get("item") {
        Some(Json::Array(values)) => {
          let entries : Array[GroupEntry] = []
          for value in values {
            match value {
              Json::Object(fields) if @property.json_truthy(
                  fields.get("item").unwrap_or(Json::null()),
                ) => entries.push(GroupItem(ItemGroup::new(value, id_source?)))
              _ => entries.push(RequestItem(Item::new(value, id_source?)))
            }
          }
          group.entries_value = @property.PropertyList::new(
            parent=group,
            options=@property.ListOptions::new(index_key="id"),
            populate=entries,
          )
        }
        _ => ()
      }
      group.auth_value = match members.get("auth") {
        Some(value) if @property.json_truthy(value) =>
          Some(RequestAuth::new(value, parent=group))
        _ => None
      }
      group.events_value = match members.get("event") {
        Some(Json::Array(values)) => EventList::new(parent=group, values~)
        _ => EventList::new(parent=group)
      }
      group.protocol_profile_value = match
        members.get("protocolProfileBehavior") {
        Some(Json::Object(values)) => Some(values)
        _ => None
      }
    }
    _ => ()
  }
  group
}

///|
pub fn GroupEntry::id(self : GroupEntry) -> String? {
  match self {
    RequestItem(item) => item.id()
    GroupItem(group) => group.property.id()
  }
}

///|
pub fn GroupEntry::name(self : GroupEntry) -> String? {
  match self {
    RequestItem(item) => item.name()
    GroupItem(group) => group.property.name()
  }
}

///|
pub fn GroupEntry::to_json(self : GroupEntry) -> Json {
  match self {
    RequestItem(item) => item.to_json()
    GroupItem(group) => group.to_json()
  }
}

///|
pub fn ItemGroup::entries(
  self : ItemGroup,
) -> @property.PropertyList[GroupEntry] {
  self.entries_value
}

///|
pub fn ItemGroup::add_entry(self : ItemGroup, entry : GroupEntry) -> Unit {
  self.entries_value.add(entry)
}

///|
pub fn ItemGroup::add_definition(self : ItemGroup, definition : Json) -> Unit {
  match definition {
    Json::Object(fields) if @property.json_truthy(
        fields.get("item").unwrap_or(Json::null()),
      ) => self.add_entry(GroupItem(ItemGroup::new(definition)))
    _ => self.add_entry(RequestItem(Item::new(definition)))
  }
}

///|
pub fn ItemGroup::for_each_item(
  self : ItemGroup,
  callback : (Item) -> Unit,
) -> Unit {
  self.for_each_item_with_parent(fn(item, _group) {
    callback(item)
    true
  })
}

///|
/// Visits leaf items depth-first with the immediate parent group. Returning
/// false stops the current group's loop only; a false return inside a nested
/// group does not stop the outer group loop (upstream forEachItem behavior).
pub fn ItemGroup::for_each_item_with_parent(
  self : ItemGroup,
  callback : (Item, ItemGroup) -> Bool,
) -> Unit {
  for entry in self.entries_value.all() {
    match entry {
      RequestItem(item) => if !callback(item, self) { break }
      GroupItem(group) => group.for_each_item_with_parent(callback)
    }
  }
}

///|
pub fn ItemGroup::for_each_item_group(
  self : ItemGroup,
  callback : (ItemGroup) -> Unit,
) -> Unit {
  self.for_each_item_group_with_parent(fn(group, _parent) { callback(group) })
}

///|
/// Recurses into child groups before invoking the callback for the group and
/// its immediate parent group.
pub fn ItemGroup::for_each_item_group_with_parent(
  self : ItemGroup,
  callback : (ItemGroup, ItemGroup) -> Unit,
) -> Unit {
  for entry in self.entries_value.all() {
    match entry {
      GroupItem(group) => {
        group.for_each_item_group_with_parent(callback)
        callback(group, self)
      }
      RequestItem(_) => ()
    }
  }
}

///|
pub fn ItemGroup::one_deep(
  self : ItemGroup,
  id_or_name : String,
) -> GroupEntry? {
  for entry in self.entries_value.all() {
    if entry.id() == Some(id_or_name) || entry.name() == Some(id_or_name) {
      return Some(entry)
    }
    match entry {
      GroupItem(group) =>
        match group.one_deep(id_or_name) {
          Some(found) => return Some(found)
          None => ()
        }
      RequestItem(_) => ()
    }
  }
  None
}

///|
pub fn ItemGroup::get_protocol_profile_behavior(
  self : ItemGroup,
) -> Map[String, Json] {
  match self.protocol_profile_value {
    Some(values) => values
    None => Map([])
  }
}

///|
pub fn ItemGroup::get_protocol_profile_behavior_resolved(
  self : ItemGroup,
) -> Map[String, Json] {
  resolved_profile_behavior(self)
}

///|
pub fn ItemGroup::set_protocol_profile_behavior(
  self : ItemGroup,
  key : String,
  value : Json,
) -> ItemGroup {
  let values = match self.protocol_profile_value {
    Some(existing) => existing
    None => Map([])
  }
  values.set(key, value)
  self.protocol_profile_value = Some(values)
  self
}

///|
pub fn ItemGroup::unset_protocol_profile_behavior(
  self : ItemGroup,
  key : String,
) -> ItemGroup {
  match self.protocol_profile_value {
    Some(values) => values.remove(key)
    None => ()
  }
  self
}

///|
pub fn ItemGroup::authorize_requests_using(
  self : ItemGroup,
  name : String?,
  definition? : Json,
) -> Unit {
  match name {
    None => {
      self.auth_value = None
      return
    }
    Some(_) => ()
  }
  let name = name.unwrap()
  if !RequestAuth::is_valid_type(name) {
    return
  }
  match self.auth_value {
    Some(auth) => {
      auth.clear(name)
      match definition {
        Some(value) => auth.select(name, definition=value)
        None => auth.select(name)
      }
    }
    None => {
      let auth = RequestAuth::empty(parent=self)
      match definition {
        Some(value) => auth.select(name, definition=value)
        None => auth.select(name)
      }
      self.auth_value = Some(auth)
    }
  }
}

///|
pub fn ItemGroup::auth(self : ItemGroup) -> RequestAuth? {
  self.auth_value
}

///|
pub fn ItemGroup::events(self : ItemGroup) -> EventList {
  self.events_value
}

///|
pub fn ItemGroup::id(self : ItemGroup) -> String? {
  self.property.id()
}

///|
pub fn ItemGroup::name(self : ItemGroup) -> String? {
  self.property.name()
}

///|
pub fn ItemGroup::to_json(self : ItemGroup) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !["item", "auth", "event", "protocolProfileBehavior"].contains(key) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  fields.set("item", self.entries_value.to_json())
  match self.auth_value {
    Some(auth) => fields.set("auth", auth.to_json())
    None => ()
  }
  fields.set("event", self.events_value.to_json())
  match self.protocol_profile_value {
    Some(values) => fields.set("protocolProfileBehavior", Json::object(values))
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_lookup(self, key) {
  match key {
    "item" => Some(self.entries_value.to_json())
    "auth" => self.auth_value.map(fn(auth) { auth.to_json() })
    "event" => Some(self.events_value.to_json())
    "protocolProfileBehavior" => self.protocol_profile_value.map(Json::object)
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_variables(_self) {
  None
}

///|
/// Folder variables remain reachable on the model/document for inspection,
/// but the SDK resolution chain does not treat them as variables.
pub fn ItemGroup::variables(self : ItemGroup) -> &@property.VariableSource? {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_event_listeners(
  self,
  name,
) {
  self.events_value.listeners_own(name).map(fn(event) { event.to_json() })
}

///|
pub impl @property.PropertyOwner for ItemGroup with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub fn ItemGroup::to_document_json(self : ItemGroup) -> Json {
  let result = self.to_json()
  match (result, self.property.field("auth")) {
    (Json::Object(fields), Some(Json::Null)) if self.auth_value is None =>
      fields.set("auth", Json::null())
    _ => ()
  }
  match result {
    Json::Object(fields) =>
      match fields.get("item") {
        Some(Json::Array(_)) => {
          let preserved = self.entries_value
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
  result
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_index_value(
  self,
  key,
) {
  match key {
    "id" => self.id()
    "name" => self.name()
    _ => None
  }
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_disabled(self) {
  match self {
    RequestItem(item) => item.property.is_disabled()
    GroupItem(group) => group.property.is_disabled()
  }
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_supports_update(
  _self,
) {
  false
}

///|
pub impl @property.PropertyItem for GroupEntry with fn item_update(
  _self,
  _source,
) {

}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_uid(self) {
  match self {
    RequestItem(item) => @property.PropertyOwner::owner_uid(item)
    GroupItem(group) => @property.PropertyOwner::owner_uid(group)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_raw_parent(self) {
  match self {
    RequestItem(item) => @property.PropertyOwner::owner_raw_parent(item)
    GroupItem(group) => @property.PropertyOwner::owner_raw_parent(group)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_set_parent(
  self,
  parent,
) {
  match self {
    RequestItem(item) => @property.PropertyOwner::owner_set_parent(item, parent)
    GroupItem(group) => @property.PropertyOwner::owner_set_parent(group, parent)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_lookup(self, key) {
  match self {
    RequestItem(item) => @property.PropertyOwner::owner_lookup(item, key)
    GroupItem(group) => @property.PropertyOwner::owner_lookup(group, key)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_variables(self) {
  match self {
    RequestItem(item) => @property.PropertyOwner::owner_variables(item)
    GroupItem(group) => @property.PropertyOwner::owner_variables(group)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_event_listeners(
  self,
  name,
) {
  match self {
    RequestItem(item) =>
      @property.PropertyOwner::owner_event_listeners(item, name)
    GroupItem(group) =>
      @property.PropertyOwner::owner_event_listeners(group, name)
  }
}

///|
pub impl @property.PropertyOwner for GroupEntry with fn owner_remove_member(
  self,
  target,
) {
  match self {
    RequestItem(item) =>
      @property.PropertyOwner::owner_remove_member(item, target)
    GroupItem(group) =>
      @property.PropertyOwner::owner_remove_member(group, target)
  }
}

///|
/// Resolves the current full ItemGroup model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn ItemGroup::to_object_resolved(
  self : ItemGroup,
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
pub fn ItemGroup::find_substitutions(self : ItemGroup) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
