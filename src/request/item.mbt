///|
pub struct Item {
  property : @property.Property
  priv sdk_meta : Map[String, Json]
  priv sdk_source : Map[String, Json]
  mut request_value : Request?
  mut responses_value : @property.PropertyList[Response]
  mut events_value : EventList
  mut protocol_profile_value : Map[String, Json]?
}

///|
pub fn Item::new(definition : Json, id_source? : @property.IdSource) -> Item {
  let item = {
    property: @property.Property::new(Some(definition)),
    sdk_meta: sdk_group_meta(definition),
    sdk_source: sdk_group_source(definition),
    request_value: None,
    responses_value: @property.PropertyList::new(
      options=@property.ListOptions::new(index_key="id"),
    ),
    events_value: EventList::new(),
    protocol_profile_value: None,
  }
  ensure_generated_id(item.property, id_source?)
  match definition {
    Json::Object(members) => {
      let request = Request::new(members.get("request").unwrap_or(Json::null()))
      @property.PropertyOwner::owner_set_parent(request, Some(item))
      item.request_value = Some(request)
      match members.get("response") {
        Some(Json::Array(values)) => {
          let responses : Array[Response] = []
          for value in values {
            responses.push(Response::new(value, id_source?))
          }
          item.responses_value = @property.PropertyList::new(
            parent=item,
            options=@property.ListOptions::new(index_key="id"),
            populate=responses,
          )
        }
        _ => ()
      }
      item.events_value = match members.get("event") {
        Some(Json::Array(values)) => EventList::new(parent=item, values~)
        _ => EventList::new(parent=item)
      }
      item.protocol_profile_value = match
        members.get("protocolProfileBehavior") {
        Some(Json::Object(values)) => Some(values)
        _ => None
      }
    }
    _ => ()
  }
  item
}

///|
pub fn Item::request(self : Item) -> Request? {
  self.request_value
}

///|
pub fn Item::responses(self : Item) -> @property.PropertyList[Response] {
  self.responses_value
}

///|
pub fn Item::events(self : Item) -> EventList {
  self.events_value
}

///|
pub fn Item::name(self : Item) -> String? {
  self.property.name()
}

///|
pub fn Item::id(self : Item) -> String? {
  self.property.id()
}

///|
pub fn Item::ensure_request(self : Item) -> Request {
  match self.request_value {
    Some(request) => request
    None => {
      let request = Request::new(Json::object({}))
      @property.PropertyOwner::owner_set_parent(request, Some(self))
      self.request_value = Some(request)
      request
    }
  }
}

///|
pub fn Item::authorize_request_using(
  self : Item,
  name : String?,
  definition? : Json,
) -> Unit {
  self.ensure_request().authorize_using(name, definition?)
}

///|
pub fn Item::get_events(self : Item, name? : String) -> Array[Event] {
  match name {
    Some(value) if value.length() > 0 =>
      self.events_value
      .inner()
      .filter(fn(event) { event.listen() == Some(value) })
    _ => self.events_value.all()
  }
}

///|
pub fn Item::get_auth(self : Item) -> RequestAuth? {
  match self.request_value {
    Some(request) =>
      match request.auth() {
        Some(auth) if auth.selected_type() is Some(name) &&
          RequestAuth::is_valid_type(name) => return Some(auth)
        _ => ()
      }
    None => ()
  }
  let mut current = @property.owner_parent(self)
  while true {
    match current {
      None => return None
      Some(owner) => {
        match owner.owner_lookup("auth") {
          Some(Json::Object(members)) =>
            match members.get("type") {
              Some(Json::String(name)) if RequestAuth::is_valid_type(name) =>
                return Some(RequestAuth::new(Json::object(members)))
              _ => ()
            }
          _ => ()
        }
        current = match owner.owner_raw_parent() {
          Some(raw) if raw.owner_is_list() =>
            match raw.owner_raw_parent() {
              Some(parent) if parent.owner_uid() == owner.owner_uid() =>
                @property.owner_parent(owner)
              _ => Some(raw)
            }
          _ => @property.owner_parent(owner)
        }
      }
    }
  }
  None
}

///|
pub fn Item::get_path(self : Item) -> Array[String?] {
  let result : Array[String?] = [self.property.name()]
  let mut parent = @property.owner_parent(self)
  while true {
    match parent {
      None => break
      Some(owner) => {
        result.push(
          match owner.owner_lookup("name") {
            Some(Json::String(text)) => Some(text)
            _ => None
          },
        )
        parent = @property.owner_parent(owner)
      }
    }
  }
  result.rev()
}

///|
pub fn Item::get_protocol_profile_behavior(self : Item) -> Map[String, Json] {
  match self.protocol_profile_value {
    Some(values) => values
    None => Map([])
  }
}

///|
pub fn Item::get_protocol_profile_behavior_resolved(
  self : Item,
) -> Map[String, Json] {
  resolved_profile_behavior(self)
}

///|
fn resolved_profile_behavior(
  start : &@property.PropertyOwner,
) -> Map[String, Json] {
  let layers : Array[Map[String, Json]] = []
  let mut current : &@property.PropertyOwner? = Some(start)
  while true {
    match current {
      None => break
      Some(owner) => {
        match owner.owner_lookup("protocolProfileBehavior") {
          Some(Json::Object(values)) => layers.push(values)
          _ => ()
        }
        current = @property.owner_parent(owner)
      }
    }
  }
  let result : Map[String, Json] = Map([])
  let mut index = layers.length() - 1
  while index >= 0 {
    layers[index].each(fn(key, value) { result.set(key, value) })
    index -= 1
  }
  result
}

///|
pub fn Item::set_protocol_profile_behavior(
  self : Item,
  key : String,
  value : Json,
) -> Item {
  let values = match self.protocol_profile_value {
    Some(existing) => existing
    None => Map([])
  }
  values.set(key, value)
  self.protocol_profile_value = Some(values)
  self
}

///|
pub fn Item::unset_protocol_profile_behavior(self : Item, key : String) -> Item {
  match self.protocol_profile_value {
    Some(values) => values.remove(key)
    None => ()
  }
  self
}

///|
pub fn Item::to_json(self : Item) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !["request", "response", "event", "protocolProfileBehavior"].contains(
            key,
          ) {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.request_value {
    Some(request) => fields.set("request", request.to_json())
    None => ()
  }
  fields.set("response", self.responses_value.to_json())
  fields.set("event", self.events_value.to_json())
  match self.protocol_profile_value {
    Some(values) => fields.set("protocolProfileBehavior", Json::object(values))
    None => ()
  }
  Json::object(fields)
}

///|
pub fn Item::to_document_json(self : Item) -> Json {
  let result = self.to_json()
  match (result, self.request_value) {
    (Json::Object(fields), Some(request)) =>
      fields.set("request", request.to_document_json())
    _ => ()
  }
  match result {
    Json::Object(fields) =>
      match fields.get("response") {
        Some(Json::Array(_)) => {
          let responses = self.responses_value
            .all()
            .map(fn(response) { response.to_document_json() })
          fields.set("response", Json::array(responses))
        }
        _ => ()
      }
    _ => ()
  }
  result
}

///|
pub impl @property.PropertyOwner for Item with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Item with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Item with fn owner_set_parent(self, parent) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Item with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Item with fn owner_lookup(self, key) {
  match key {
    "request" => self.request_value.map(fn(request) { request.to_json() })
    "response" => Some(self.responses_value.to_json())
    "event" => Some(self.events_value.to_json())
    "protocolProfileBehavior" => self.protocol_profile_value.map(Json::object)
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Item with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Item with fn owner_event_listeners(
  self,
  name,
) {
  self.events_value.listeners_own(name).map(fn(event) { event.to_json() })
}

///|
pub impl @property.PropertyOwner for Item with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for Item with fn item_index_value(self, key) {
  match key {
    "id" => self.property.id()
    "name" => self.property.name()
    _ => None
  }
}

///|
pub impl @property.PropertyItem for Item with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Item with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Item with fn item_disabled(self) {
  self.property.is_disabled()
}

///|
pub impl @property.PropertyItem for Item with fn item_supports_update(_self) {
  false
}

///|
pub impl @property.PropertyItem for Item with fn item_update(_self, _source) {

}

///|
/// Resolves the current full Item model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Item::to_object_resolved(
  self : Item,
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
pub fn Item::find_substitutions(self : Item) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
