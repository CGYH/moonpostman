///|
pub struct Event {
  property : @property.Property
  mut listen_name : String?
  mut script_value : Script?
}

///|
pub fn Event::new(definition : Json) -> Event {
  let event = {
    property: @property.Property::new(Some(definition)),
    listen_name: None,
    script_value: None,
  }
  if @property.json_truthy(definition) {
    event.update(definition)
  }
  event
}

///|
pub fn Event::from_script(listen : String, script : Script) -> Event {
  let event = {
    property: @property.Property::empty(),
    listen_name: Some(listen),
    script_value: Some(script),
  }
  @property.PropertyOwner::owner_set_parent(script, Some(event))
  event
}

///|
pub fn Event::update(self : Event, definition : Json) -> Unit {
  match definition {
    Json::Object(members) => {
      if members.contains("listen") {
        self.listen_name = match members.get("listen") {
          Some(Json::String(name)) => Some(name)
          _ => None
        }
      }
      if members.contains("script") {
        match members.get("script") {
          Some(Json::String(_))
          | Some(Json::Array(_))
          | Some(Json::Object(_)) => {
            let script = Script::new(
              members.get("script").unwrap_or(Json::null()),
            )
            @property.PropertyOwner::owner_set_parent(script, Some(self))
            self.script_value = Some(script)
          }
          _ => ()
        }
      }
    }
    _ => ()
  }
}

///|
pub fn Event::set_script(self : Event, script : Script) -> Unit {
  @property.PropertyOwner::owner_set_parent(script, Some(self))
  self.script_value = Some(script)
}

///|
pub fn Event::listen(self : Event) -> String? {
  self.listen_name
}

///|
pub fn Event::script(self : Event) -> Script? {
  self.script_value
}

///|
pub fn Event::is_disabled(self : Event) -> Bool {
  self.property.is_disabled()
}

///|
pub fn Event::id(self : Event) -> String? {
  self.property.id()
}

///|
pub fn Event::to_json(self : Event) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.property.to_json() {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if key != "listen" && key != "script" {
          fields.set(key, value)
        }
      })
    _ => ()
  }
  match self.listen_name {
    Some(name) => fields.set("listen", Json::string(name))
    None => ()
  }
  match self.script_value {
    Some(script) => fields.set("script", script.to_json())
    None => ()
  }
  Json::object(fields)
}

///|
pub impl @property.PropertyOwner for Event with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for Event with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
pub impl @property.PropertyOwner for Event with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
pub impl @property.PropertyOwner for Event with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
pub impl @property.PropertyOwner for Event with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for Event with fn owner_lookup(self, key) {
  match key {
    "listen" => self.listen_name.map(Json::string)
    "script" => self.script_value.map(fn(script) { script.to_json() })
    _ => @property.PropertyOwner::owner_lookup(self.property, key)
  }
}

///|
pub impl @property.PropertyOwner for Event with fn owner_variables(self) {
  self.property.variables()
}

///|
pub impl @property.PropertyOwner for Event with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
pub impl @property.PropertyItem for Event with fn item_index_value(self, key) {
  match key {
    "id" => self.property.id()
    "listen" => self.listen_name
    _ => @property.PropertyItem::item_index_value(self.property, key)
  }
}

///|
pub impl @property.PropertyItem for Event with fn item_value(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Event with fn item_json(self) {
  self.to_json()
}

///|
pub impl @property.PropertyItem for Event with fn item_disabled(self) {
  self.is_disabled()
}

///|
pub impl @property.PropertyItem for Event with fn item_supports_update(_self) {
  true
}

///|
pub impl @property.PropertyItem for Event with fn item_update(self, source) {
  self.update(source.to_json())
}

///|
/// Resolves the current full Event model, not only its base property
/// projection, using its owner/ancestor variable chain.
pub fn Event::to_object_resolved(
  self : Event,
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
pub fn Event::find_substitutions(self : Event) -> Array[String] {
  @property.find_substitutions(self.to_json())
}
