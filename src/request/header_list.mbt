///|
pub struct HeaderList {
  items : @property.PropertyList[Header]
}

///|
pub fn HeaderList::new(
  parent? : &@property.PropertyOwner,
  headers? : Array[Header],
) -> HeaderList {
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(
        index_key="key",
        case_insensitive=true,
        allows_multiple_values=true,
      ),
      populate=headers.unwrap_or([]),
    ),
  }
}

///|
pub fn HeaderList::parse(
  text : String,
  parent? : &@property.PropertyOwner,
) -> HeaderList {
  let headers : Array[Header] = []
  for definition in Header::parse(text) {
    headers.push(Header::new(definition))
  }
  HeaderList::new(headers~, parent?)
}

///|
pub fn HeaderList::from_text(
  text : String,
  parent? : &@property.PropertyOwner,
) -> HeaderList {
  HeaderList::parse(text, parent?)
}

///|
pub fn HeaderList::from_json(
  values : Array[Json],
  parent? : &@property.PropertyOwner,
) -> HeaderList {
  let headers : Array[Header] = []
  for value in values {
    match value {
      Json::String(text) => headers.push(Header::from_text(text))
      _ => headers.push(Header::new(value))
    }
  }
  HeaderList::new(headers~, parent?)
}

///|
pub fn HeaderList::from_object(
  values : Map[String, Json],
  parent? : &@property.PropertyOwner,
) -> HeaderList {
  let headers : Array[Header] = []
  values.each(fn(key, value) {
    headers.push(
      Header::new(Json::object({ "key": Json::string(key), "value": value })),
    )
  })
  HeaderList::new(headers~, parent?)
}

///|
pub fn HeaderList::count(self : HeaderList) -> Int32 {
  self.items.count()
}

///|
pub fn HeaderList::all(self : HeaderList) -> Array[Header] {
  self.items.all()
}

///|
pub fn HeaderList::one(self : HeaderList, key : String) -> Header? {
  self.items.one(key)
}

///|
pub fn HeaderList::get(self : HeaderList, key : String) -> String? {
  match self.one(key) {
    Some(header) =>
      match header.value() {
        Some(Json::String(value)) => Some(value)
        Some(value) => Some(@variable.js_string(value))
        None => None
      }
    None => None
  }
}

///|
pub fn HeaderList::add(self : HeaderList, header : Header) -> Unit {
  self.items.add(header)
}

///|
pub fn HeaderList::repopulate(
  self : HeaderList,
  headers : Array[Header],
) -> Unit {
  self.items.repopulate(headers)
}

///|
pub fn HeaderList::remove_key(self : HeaderList, key : String) -> Unit {
  self.items.remove_key(key)
}

///|
pub fn HeaderList::to_json(self : HeaderList) -> Json {
  self.items.to_json()
}

///|
pub fn HeaderList::to_string(self : HeaderList, separator? : String) -> String {
  Header::unparse(self.items.all(), separator?)
}

///|
pub fn HeaderList::content_size(self : HeaderList) -> Int32 {
  if self.count() == 0 {
    0
  } else {
    self.to_string().length().to_int()
  }
}

///|
pub fn HeaderList::inner(self : HeaderList) -> @property.PropertyList[Header] {
  self.items
}

///|
pub fn HeaderList::meta(
  self : HeaderList,
  keys? : Array[String],
) -> Map[String, Json] {
  self.items.meta(keys?)
}

///|
pub fn HeaderList::parent(self : HeaderList) -> &@property.PropertyOwner? {
  self.items.parent()
}

///|
pub fn HeaderList::set_parent(
  self : HeaderList,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.items.set_parent(parent)
}

///|
pub fn HeaderList::for_each_parent(
  self : HeaderList,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.items.for_each_parent(iterator, with_root~)
}

///|
pub fn HeaderList::find_in_parents(self : HeaderList, key : String) -> Json? {
  self.items.find_in_parents(key)
}

///|
pub fn HeaderList::find_parent_containing(
  self : HeaderList,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.items.find_parent_containing(predicate)
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_raw_parent(self) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_is_list(_self) {
  true
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_lookup(self, key) {
  @property.PropertyOwner::owner_lookup(self.items, key)
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for HeaderList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}
