///|
priv struct EventParent {
  property : @property.Property
  mut events_value : @request.EventList?
}

///|
fn EventParent::new(definitions : Array[Json]) -> EventParent {
  let parent = { property: @property.Property::empty(), events_value: None, }
  parent.events_value = Some(
    @request.EventList::new(parent~, values=definitions),
  )
  parent
}

///|
fn event_definition(id : String, listen : String, disabled : Bool) -> Json {
  Json::object({
    "id": Json::string(id),
    "listen": Json::string(listen),
    "disabled": Json::boolean(disabled),
    "script": Json::object({ "exec": Json::string("data only") }),
  })
}

///|
impl @property.PropertyOwner for EventParent with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.property)
}

///|
impl @property.PropertyOwner for EventParent with fn owner_raw_parent(self) {
  self.property.raw_parent()
}

///|
impl @property.PropertyOwner for EventParent with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.property, parent)
}

///|
impl @property.PropertyOwner for EventParent with fn owner_is_list(_self) {
  false
}

///|
impl @property.PropertyOwner for EventParent with fn owner_lookup(self, key) {
  @property.PropertyOwner::owner_lookup(self.property, key)
}

///|
impl @property.PropertyOwner for EventParent with fn owner_variables(self) {
  self.property.variables()
}

///|
impl @property.PropertyOwner for EventParent with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.property, target)
}

///|
impl @property.PropertyOwner for EventParent with fn owner_event_listeners(
  self,
  name,
) {
  match self.events_value {
    Some(events) =>
      events.listeners_own(name).map(fn(event) { event.to_json() })
    None => []
  }
}

///|
test "event list serializes and appends variadic script definitions" {
  let list = @request.EventList::new(values=[
    Json::object({
      "listen": Json::string("test"),
      "id": Json::string("my-test-script-1"),
      "script": Json::object({
        "id": Json::string("test-script-1"),
        "type": Json::string("text/javascript"),
        "exec": Json::string("console.log(\"hello\");"),
        "packages": Json::object({
          "package1": Json::object({ "id": Json::string("script-package-1") }),
        }),
      }),
    }),
  ])
  list.add_json(
    Json::object({
      "listen": Json::string("prerequest"),
      "script": Json::string("console.log(\"Nothing to see here\");"),
    }),
  )
  assert_eq(list.count(), 2)
  assert_eq(list.all()[0].id(), Some("my-test-script-1"))
  assert_eq(
    list.all()[0].script().unwrap().exec(),
    Some(["console.log(\"hello\");"]),
  )
  assert_eq(list.all()[1].listen(), Some("prerequest"))
  assert_eq(
    list.all()[1].script().unwrap().exec(),
    Some(["console.log(\"Nothing to see here\");"]),
  )
}

///|
test "event list listeners own filters disabled and exact listener names" {
  let list = @request.EventList::new(values=[
    event_definition("test-disabled", "test", true),
    event_definition("test-enabled", "test", false),
    event_definition("prerequest-disabled", "prerequest", true),
  ])
  let listeners = list.listeners_own("test")
  assert_eq(listeners.length(), 1)
  assert_eq(listeners[0].id(), Some("test-enabled"))
  assert_eq(list.listeners_own("Test").length(), 0)
  assert_eq(list.listeners_own("missing").length(), 0)
  assert_eq(list.count(), 3)
}

///|
test "event list inherits parent listeners without mutating either list" {
  let parent = EventParent::new([
    event_definition("parent-test", "test", false),
    event_definition("parent-disabled", "prerequest", true),
  ])
  let child = @request.EventList::new(parent~, values=[
    event_definition("child-test", "test", false),
    event_definition("child-prerequest", "prerequest", false),
  ])
  let listeners = child.listeners("test")
  assert_eq(listeners.length(), 2)
  assert_eq(listeners[0].id(), Some("parent-test"))
  assert_eq(listeners[1].id(), Some("child-test"))
  assert_eq(child.listeners("prerequest").length(), 1)
  assert_eq(child.listeners("prerequest")[0].id(), Some("child-prerequest"))
  assert_eq(child.listeners("missing").length(), 0)
  assert_eq(child.count(), 2)
  assert_eq(parent.events_value.unwrap().count(), 2)
  assert_eq(child.listeners_own("test").length(), 1)
}
