///|
pub struct EventList {
  items : @property.PropertyList[Event]
}

///|
pub fn EventList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> EventList {
  let events : Array[Event] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        events.push(Event::new(definition))
      }
    None => ()
  }
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(index_key="id"),
      populate=events,
    ),
  }
}

///|
pub fn EventList::count(self : EventList) -> Int32 {
  self.items.count()
}

///|
pub fn EventList::all(self : EventList) -> Array[Event] {
  self.items.all()
}

///|
pub fn EventList::add(self : EventList, event : Event) -> Unit {
  self.items.add(event)
}

///|
pub fn EventList::add_json(self : EventList, definition : Json) -> Unit {
  self.add(Event::new(definition))
}

///|
pub fn EventList::listeners_own(
  self : EventList,
  name : String,
) -> Array[Event] {
  self.items.filter(fn(event) {
    !event.is_disabled() && event.listen() == Some(name)
  })
}

///|
pub fn EventList::listeners(self : EventList, name : String) -> Array[Event] {
  let own = self.listeners_own(name)
  let inherited = self.inherited_listeners(name)
  let result : Array[Event] = []
  for event in inherited {
    result.push(event)
  }
  for event in own {
    result.push(event)
  }
  result
}

///|
fn EventList::inherited_listeners(
  self : EventList,
  name : String,
) -> Array[Event] {
  let mut result : Array[Event] = []
  let own = self.listeners_own(name).map(fn(event) { event.to_json() })
  let mut direct_parent = true
  let mut parent = @property.PropertyOwner::owner_raw_parent(self)
  while true {
    match parent {
      None => break
      Some(owner) => {
        let definitions = @property.PropertyOwner::owner_event_listeners(
          owner, name,
        )
        // An Item/ItemGroup exposes this same list as its own events. The
        // direct owner's copy is already appended by listeners(), so only
        // distinct parent lists contribute inherited events here.
        if definitions.length() > 0 && !(direct_parent && definitions == own) {
          let events : Array[Event] = []
          for definition in definitions {
            events.push(Event::new(definition))
          }
          result = events + result
        }
        direct_parent = false
        parent = match owner.owner_raw_parent() {
          Some(raw) if raw.owner_is_list() => raw.owner_raw_parent()
          _ => @property.owner_parent(owner)
        }
      }
    }
  }
  result
}

///|
pub fn EventList::to_json(self : EventList) -> Json {
  self.items.to_json()
}

///|
pub fn EventList::inner(self : EventList) -> @property.PropertyList[Event] {
  self.items
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_raw_parent(self) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_is_list(_self) {
  true
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_lookup(_self, _key) {
  None
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_event_listeners(
  self,
  name,
) {
  self.listeners_own(name).map(fn(event) { event.to_json() })
}

///|
pub impl @property.PropertyOwner for EventList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}
