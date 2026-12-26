///|
/// A configurable list member used to exercise every list operation without a
/// later collection type.
struct FakeItem {
  uid : Int32
  fields : Map[String, Json]
  mut disabled_flag : Bool
  mut supports_update_flag : Bool
  mut parent_ref : &@property.PropertyOwner?
}

///|
fn FakeItem::new(key : String, value : String) -> FakeItem {
  {
    uid: @property.next_uid(),
    fields: Map([("keyAttr", Json::string(key)), ("value", Json::string(value))]),
    disabled_flag: false,
    supports_update_flag: true,
    parent_ref: None,
  }
}

///|
fn FakeItem::from_fields(fields : Map[String, Json]) -> FakeItem {
  {
    uid: @property.next_uid(),
    fields,
    disabled_flag: false,
    supports_update_flag: true,
    parent_ref: None,
  }
}

///|
fn FakeItem::with_disabled(self : FakeItem, disabled : Bool) -> FakeItem {
  self.disabled_flag = disabled
  self
}

///|
fn FakeItem::without_update(self : FakeItem) -> FakeItem {
  self.supports_update_flag = false
  self
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_uid(self) {
  self.uid
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_raw_parent(self) {
  self.parent_ref
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_set_parent(self, parent) {
  self.parent_ref = parent
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_is_list(_self) {
  false
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_lookup(self, key) {
  self.fields.get(key)
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_variables(_self) {
  None
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
impl @property.PropertyOwner for FakeItem with fn owner_remove_member(
  _self,
  _target,
) -> Unit {

}

///|
impl @property.PropertyItem for FakeItem with fn item_index_value(self, key) {
  match self.fields.get(key) {
    Some(value) => @property.json_string_value(value)
    None => None
  }
}

///|
impl @property.PropertyItem for FakeItem with fn item_value(self) {
  match self.fields.get("value") {
    Some(value) => value
    None => Json::null()
  }
}

///|
impl @property.PropertyItem for FakeItem with fn item_json(self) {
  let copy : Map[String, Json] = Map([])
  self.fields.each(fn(key, value) { copy.set(key, value) })
  Json::object(copy)
}

///|
impl @property.PropertyItem for FakeItem with fn item_disabled(self) {
  self.disabled_flag
}

///|
impl @property.PropertyItem for FakeItem with fn item_supports_update(self) {
  self.supports_update_flag
}

///|
impl @property.PropertyItem for FakeItem with fn item_update(self, source) {
  source.fields.each(fn(key, value) { self.fields.set(key, value) })
}

///|
fn fake_list(
  items : Array[FakeItem],
  options? : @property.ListOptions,
) -> @property.PropertyList[FakeItem] {
  @property.PropertyList::new(
    options=options.unwrap_or(@property.ListOptions::new(index_key="keyAttr")),
    populate=items,
  )
}

///|
fn list_ids(list : @property.PropertyList[FakeItem]) -> Array[String] {
  list.map(fn(item) {
    match item.fields.get("keyAttr") {
      Some(Json::String(key)) => key
      _ => ""
    }
  })
}

///|
fn ids_text(ids : Array[String]) -> String {
  let builder = StringBuilder(capacity=32)
  for index, id in ids {
    if index > 0 {
      builder.write_char(',')
    }
    builder.write_string(id)
  }
  builder.to_string()
}

///|
test "PropertyList looks up by a custom index key only" {
  let list = fake_list([FakeItem::new("yoLoLo", "what")])
  assert_true(list.one("woahwoah") is None)
  assert_true(list.one("Yololo") is None)
  assert_eq(
    list.one("yoLoLo").unwrap().fields.get("value"),
    Some(Json::string("what")),
  )
}

///|
test "PropertyList performs case-insensitive lookup when configured" {
  let list = fake_list(
    [FakeItem::new("yoLoLo", "what")],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      case_insensitive=true,
    ),
  )
  assert_eq(
    list.one("yOlOlO").unwrap().fields.get("value"),
    Some(Json::string("what")),
  )
  assert_eq(
    list.one("Yololo").unwrap().fields.get("value"),
    Some(Json::string("what")),
  )
}

///|
test "PropertyList remove by key respects case sensitivity" {
  let list = fake_list([FakeItem::new("yoLoLo", "what")])
  assert_eq(list.count(), 1)
  list.remove_key("Yololo")
  assert_eq(list.count(), 1)
  assert_eq(list.reference_count("yoLoLo"), 1)
  list.remove_key("yoLoLo")
  assert_eq(list.count(), 0)
  assert_eq(list.reference_count("yoLoLo"), 0)
}

///|
test "PropertyList remove by key is case insensitive when configured" {
  let list = fake_list(
    [FakeItem::new("yoLoLo", "what")],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      case_insensitive=true,
    ),
  )
  assert_eq(list.count(), 1)
  list.remove_key("Yololo")
  assert_eq(list.count(), 0)
  assert_eq(list.reference_count("yololo"), 0)
}

///|
test "PropertyList removes by predicate and unlinks parents" {
  let first = FakeItem::new("yoLoLo1", "what")
  let second = FakeItem::new("yoLoLo2", "where")
  let list = fake_list([first, second])
  list.remove_if(fn(item) {
    item.fields.get("value") == Some(Json::string("what"))
  })
  assert_eq(list.count(), 1)
  assert_eq(ids_text(list_ids(list)), "yoLoLo2")
  assert_true(@property.PropertyOwner::owner_raw_parent(first) is None)
  match @property.PropertyOwner::owner_raw_parent(second) {
    Some(owner) =>
      assert_eq(@property.PropertyOwner::owner_uid(owner), list.uid)
    None => abort("expected the new list as parent")
  }
}

///|
test "PropertyList clear empties members and references" {
  let first = FakeItem::new("yoLoLo1", "what")
  let second = FakeItem::new("yoLoLo2", "where")
  let list = fake_list([first, second])
  list.clear()
  assert_eq(list.count(), 0)
  assert_eq(list.reference_count("yoLoLo1"), 0)
  assert_true(@property.PropertyOwner::owner_raw_parent(first) is None)
}

///|
test "PropertyList repopulate clears and adds new members" {
  let list = fake_list([
    FakeItem::new("yoLoLo1", "what"),
    FakeItem::new("yoLoLo2", "where"),
  ])
  list.repopulate([
    FakeItem::new("yoLoLo3", "what"),
    FakeItem::new("yoLoLo4", "where"),
  ])
  assert_eq(list.count(), 2)
  assert_eq(
    ids_text(
      list.map(fn(item) {
        match item.fields.get("keyAttr") {
          Some(Json::String(key)) => key
          _ => ""
        }
      }),
    ),
    "yoLoLo3,yoLoLo4",
  )
}

///|
test "PropertyList append moves an existing member to the end" {
  let list = fake_list([])
  let maverick = FakeItem::new("maverick", "m")
  let goose = FakeItem::new("goose", "g")
  let stinger = FakeItem::new("stinger", "s")
  list.append(maverick)
  list.append(goose)
  list.append(stinger)
  list.append(goose)
  assert_eq(ids_text(list_ids(list)), "maverick,stinger,goose")
}

///|
test "PropertyList prepend moves an existing member to the front" {
  let list = fake_list([])
  let maverick = FakeItem::new("maverick", "m")
  let goose = FakeItem::new("goose", "g")
  let stinger = FakeItem::new("stinger", "s")
  list.prepend(maverick)
  list.prepend(goose)
  list.prepend(stinger)
  list.prepend(goose)
  assert_eq(ids_text(list_ids(list)), "goose,stinger,maverick")
}

///|
test "PropertyList insert places before an item or a key" {
  let list = fake_list([])
  let maverick = FakeItem::new("maverick", "m")
  let goose = FakeItem::new("goose", "g")
  let stinger = FakeItem::new("stinger", "s")
  list.insert(maverick)
  list.insert(goose)
  list.insert(stinger, before=goose)
  assert_eq(ids_text(list_ids(list)), "maverick,stinger,goose")
  let other = fake_list([maverick, goose])
  other.insert_before_key(stinger, "goose")
  assert_eq(ids_text(list_ids(other)), "maverick,stinger,goose")
}

///|
test "PropertyList insertAfter falls back to the beginning" {
  let list = fake_list([])
  let maverick = FakeItem::new("maverick", "m")
  let goose = FakeItem::new("goose", "g")
  list.insert(maverick)
  list.insert_after(goose)
  assert_eq(ids_text(list_ids(list)), "goose,maverick")
}

///|
test "PropertyList reorders before and after references" {
  let maverick = FakeItem::new("maverick", "m")
  let goose = FakeItem::new("goose", "g")
  let stinger = FakeItem::new("stinger", "s")
  let list = fake_list([maverick, goose, stinger])
  list.insert(goose, before=maverick)
  assert_eq(ids_text(list_ids(list)), "goose,maverick,stinger")
  let list2 = fake_list([maverick, goose, stinger])
  list2.insert(maverick, before=stinger)
  assert_eq(ids_text(list_ids(list2)), "goose,maverick,stinger")
  let list3 = fake_list([maverick, goose, stinger])
  list3.insert_after(stinger, after=maverick)
  assert_eq(ids_text(list_ids(list3)), "maverick,stinger,goose")
  let list4 = fake_list([maverick, goose, stinger])
  list4.insert_after(goose, after=stinger)
  assert_eq(ids_text(list_ids(list4)), "maverick,stinger,goose")
  let list5 = fake_list([maverick, goose, stinger])
  list5.insert_after(maverick, after=goose)
  assert_eq(ids_text(list_ids(list5)), "goose,maverick,stinger")
}

///|

///|
test "PropertyList moves a member between two lists" {
  let moving = FakeItem::new("moving", "value")
  let old_list = fake_list([moving])
  let new_list = fake_list([])
  new_list.append(moving)
  assert_eq(old_list.count(), 0)
  assert_eq(new_list.count(), 1)
  match @property.PropertyOwner::owner_raw_parent(moving) {
    Some(owner) =>
      assert_eq(@property.PropertyOwner::owner_uid(owner), new_list.uid)
    None => abort("expected the new list as parent")
  }
}

///|
test "PropertyList keeps multi-value references consistent" {
  let first = FakeItem::new("key1", "val1")
  let second = FakeItem::new("key1", "val2")
  let third = FakeItem::new("key2", "val3")
  let list = fake_list(
    [first, second, third],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      allows_multiple_values=true,
    ),
  )
  assert_eq(list.reference_count("key1"), 2)
  assert_eq(list.reference_count("key2"), 1)
  assert_eq(
    list.one("key1").unwrap().fields.get("value"),
    Some(Json::string("val2")),
  )
  assert_true(list.one("missing") is None)
}

///|
test "PropertyList removes only the matching multi-value member" {
  let first = FakeItem::new("key1", "val1")
  let second = FakeItem::new("key1", "val2")
  let third = FakeItem::new("key2", "val3")
  let list = fake_list(
    [first, second, third],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      allows_multiple_values=true,
    ),
  )
  list.remove_if(fn(item) {
    item.fields.get("value") == Some(Json::string("val2"))
  })
  assert_eq(list.reference_count("key1"), 1)
  assert_eq(
    list.one("key1").unwrap().fields.get("value"),
    Some(Json::string("val1")),
  )
  list.remove_key("key1")
  assert_eq(list.reference_count("key1"), 0)
}

///|
test "PropertyList reports itself as a list owner" {
  let list = fake_list([])
  assert_true(@property.PropertyOwner::owner_is_list(list))
  assert_false(
    @property.PropertyOwner::owner_is_list(@property.Property::empty()),
  )
}

///|
test "PropertyList toObject handles the default projection" {
  let list = fake_list(
    [
      FakeItem::new("key1", "val1"),
      FakeItem::new("key1", "val2"),
      FakeItem::new("key2", "val3"),
    ],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      case_insensitive=true,
    ),
  )
  let object = list.to_object()
  assert_eq(object.get("key1"), Some(Json::string("val2")))
  assert_eq(object.get("key2"), Some(Json::string("val3")))
}

///|
test "PropertyList toObject can preserve original case" {
  let list = fake_list(
    [
      FakeItem::new("key1", "val1"),
      FakeItem::new("KEY1", "val2").with_disabled(true),
      FakeItem::new("key2", "val3"),
    ],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      case_insensitive=true,
    ),
  )
  let object = list.to_object(case_sensitive=true)
  assert_eq(object.get("key1"), Some(Json::string("val1")))
  assert_eq(object.get("KEY1"), Some(Json::string("val2")))
  assert_eq(object.get("key2"), Some(Json::string("val3")))
}

///|
test "PropertyList toObject excludes disabled members" {
  let list = fake_list([
    FakeItem::new("key1", "val1"),
    FakeItem::new("key2", "val2").with_disabled(true),
    FakeItem::new("key3", "val3"),
  ])
  let object = list.to_object(exclude_disabled=true)
  assert_eq(object.get("key1"), Some(Json::string("val1")))
  assert_eq(object.contains("key2"), false)
  assert_eq(object.get("key3"), Some(Json::string("val3")))
}

///|
test "PropertyList toObject aggregates multiple values" {
  let list = fake_list(
    [
      FakeItem::new("key1", "val1"),
      FakeItem::new("key1", "val2"),
      FakeItem::new("key2", "val3"),
    ],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      allows_multiple_values=true,
    ),
  )
  let object = list.to_object()
  assert_eq(
    object.get("key1"),
    Some(Json::array([Json::string("val1"), Json::string("val2")])),
  )
  assert_eq(object.get("key2"), Some(Json::string("val3")))
}

///|
test "PropertyList toObject sanitizes empty keys only when asked" {
  let list = fake_list([
    FakeItem::new("", "val1"),
    FakeItem::new("key1", "val2"),
  ])
  let unsanitized = list.to_object()
  assert_eq(unsanitized.get(""), Some(Json::string("val1")))
  let sanitized = list.to_object(sanitize_keys=true)
  assert_eq(sanitized.contains(""), false)
  assert_eq(sanitized.get("key1"), Some(Json::string("val2")))
}

///|
test "PropertyList get returns the member value" {
  let list = fake_list([
    FakeItem::new("key1", "val1"),
    FakeItem::new("key1", "val2"),
    FakeItem::new("key2", "val3"),
  ])
  assert_eq(list.get("key1"), Some(Json::string("val2")))
  assert_eq(list.get("missing"), None)
}

///|
test "PropertyList filter and find use the supplied rules" {
  let list = fake_list([
    FakeItem::new("foo", "bar"),
    FakeItem::new("alpha", "bar"),
    FakeItem::new("gamma", "baz"),
  ])
  let filtered = list.filter(fn(item) {
    item.fields.get("value") == Some(Json::string("bar"))
  })
  assert_eq(filtered.length(), 2)
  assert_eq(filtered[0].fields.get("keyAttr"), Some(Json::string("foo")))
  let found = list.find(fn(item) {
    item.fields.get("keyAttr") == Some(Json::string("gamma"))
  })
  assert_eq(found.unwrap().fields.get("value"), Some(Json::string("baz")))
}

///|
test "PropertyList eachParent walks raw parents and reports the previous one" {
  let parent = TestOwner::new("parent").with_value(
    "level",
    Json::string("parent"),
  )
  let child_list = fake_list([])
  child_list.set_parent(parent)
  let names : Array[String] = []
  child_list.each_parent(fn(owner, previous) {
    names.push(owner_name(owner))
    if previous is None {
      names.push("first")
    }
  })
  assert_eq(join_names(names), "parent,first")
}

///|
test "PropertyList insert supports hasOwnProperty as a key" {
  let list = fake_list([])
  let first = FakeItem::new("hasOwnProperty", "0")
  let second = FakeItem::new("hasOwnProperty", "1")
  list.populate([first])
  list.insert(second)
  assert_eq(list.reference_count("hasOwnProperty"), 2)
}

///|
test "PropertyList add ignores absent definitions" {
  let list = fake_list([])
  list.add_optional(None)
  assert_eq(list.count(), 0)
}

///|
test "PropertyList upsert adds a new member and returns true" {
  let list = fake_list([])
  let added = list.upsert(FakeItem::new("key2", "value2"))
  assert_eq(added, true)
  assert_eq(list.count(), 1)
}

///|
test "PropertyList upsert updates an existing member and returns false" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  let added = list.upsert(FakeItem::new("key1", "value1-updated"))
  assert_eq(added, false)
  assert_eq(
    list.one("key1").unwrap().fields.get("value"),
    Some(Json::string("value1-updated")),
  )
}

///|
test "PropertyList remove_item removes only the same identity and unlinks it" {
  let first = FakeItem::new("key1", "val1")
  let second = FakeItem::new("key1", "val2")
  let outsider = FakeItem::new("key1", "outsider")
  let list = fake_list(
    [first, second],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      allows_multiple_values=true,
    ),
  )
  list.remove_item(first)
  assert_eq(list.count(), 1)
  assert_eq(
    list.one("key1").unwrap().fields.get("value"),
    Some(Json::string("val2")),
  )
  assert_true(@property.PropertyOwner::owner_raw_parent(first) is None)
  assert_eq(
    @property.PropertyOwner::owner_uid(list.idx(0).unwrap()),
    second.uid,
  )
  list.remove_item(outsider)
  assert_eq(list.count(), 1)
}

///|
test "PropertyList assimilate raises when an existing member cannot update" {
  let existing = FakeItem::new("key1", "value1").without_update()
  let list = fake_list([existing])
  let source = fake_list([FakeItem::new("key1", "value1-updated")])
  let raised = try {
    list.assimilate(source)
    false
  } catch {
    @property.PropertyListError::UpdateUnsupported => true
  }
  assert_true(raised)
  assert_eq(list.get("key1"), Some(Json::string("value1")))
}

///|
test "PropertyList upsert raises when update is unsupported" {
  let list = fake_list([FakeItem::new("key1", "value1").without_update()])
  let raised = try {
    let _ = list.upsert(FakeItem::new("key1", "value1-updated"))
    false
  } catch {
    @property.PropertyListError::UpdateUnsupported => true
  }
  assert_true(raised)
}

///|
test "PropertyList assimilate adds and updates members" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  let source = fake_list([FakeItem::new("key2", "value2")])
  list.assimilate(source)
  assert_eq(ids_text(list_ids(list)), "key1,key2")
  let source_update = fake_list([FakeItem::new("key1", "value1-new")])
  list.assimilate(source_update)
  assert_eq(
    list.one("key1").unwrap().fields.get("value"),
    Some(Json::string("value1-new")),
  )
}

///|
test "PropertyList assimilate prunes members missing from the source" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  let source = fake_list([FakeItem::new("key2", "value2")])
  list.assimilate(source, prune=true)
  assert_eq(ids_text(list_ids(list)), "key2")
}

///|
test "PropertyList assimilate accepts a plain member array" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  list.assimilate_members([FakeItem::new("key2", "value2")])
  assert_eq(ids_text(list_ids(list)), "key1,key2")
}

///|
test "PropertyList assimilate accepts an empty member array" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  list.assimilate_members([])
  assert_eq(ids_text(list_ids(list)), "key1")
}

///|
test "PropertyList toJSON is an empty array when empty" {
  let list = fake_list([])
  assert_eq(list.to_json(), Json::array([]))
}

///|
test "PropertyList toJSON serialises members and keeps null and false" {
  let first = FakeItem::from_fields(
    Map([("key", Json::string("alpha")), ("value", Json::null())]),
  )
  let second = FakeItem::from_fields(
    Map([("key", Json::string("beta")), ("value", Json::boolean(false))]),
  )
  let list = @property.PropertyList::new(
    options=@property.ListOptions::new(index_key="key"),
    populate=[first, second],
  )
  assert_eq(
    list.to_json(),
    Json::array([
      Json::object({ "key": Json::string("alpha"), "value": Json::null() }),
      Json::object({
        "key": Json::string("beta"),
        "value": Json::boolean(false),
      }),
    ]),
  )
}

///|
test "PropertyList toJSON serialises @property.Property members through to_json" {
  let property = @property.Property::new(
    Some(
      Json::object({
        "id": Json::string("prop-id"),
        "name": Json::string("prop"),
      }),
    ),
  )
  let list : @property.PropertyList[@property.Property] = @property.PropertyList::new(
    options=@property.ListOptions::new(index_key="id"),
    populate=[property],
  )
  assert_eq(
    list.to_json(),
    Json::array([
      Json::object({
        "id": Json::string("prop-id"),
        "name": Json::string("prop"),
      }),
    ]),
  )
}

///|
test "PropertyList has checks keys, items and values" {
  let list = fake_list(
    [
      FakeItem::new("key1", "val1"),
      FakeItem::new("key1", "val2"),
      FakeItem::new("key1", "val3"),
      FakeItem::new("key2", "val4"),
    ],
    options=@property.ListOptions::new(
      index_key="keyAttr",
      case_insensitive=true,
      allows_multiple_values=true,
    ),
  )
  assert_true(list.has_key("key1"))
  assert_false(list.has_key("missing"))
  assert_true(list.has_item(list.idx(0).unwrap()))
  assert_true(list.has_value("key1", Json::string("val1")))
  assert_true(list.has_value("key1", Json::string("val2")))
  assert_true(list.has_value("key1", Json::string("val3")))
  assert_false(list.has_value("key1", Json::string("val4")))
  assert_false(list.has_value("key4", Json::string("val3")))
  assert_true(list.has_value("key2", Json::string("val4")))
}

///|
test "PropertyList toString returns empty when the type has no constructor" {
  let list = fake_list(
    [FakeItem::new("key1", "value1")],
    options=@property.ListOptions::new(to_string_fallback=""),
  )
  assert_eq(list.to_string(), "")
}

///|
test "PropertyList toString falls back to Object representation without unparse" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  assert_eq(list.to_string(), "[object Object]")
}

///|
test "PropertyList toString uses unparse when defined" {
  let list = fake_list([FakeItem::new("key1", "value1")])
  list.set_unparse(fn(items) { "count=" + items.length().to_string() })
  assert_eq(list.to_string(), "count=1")
}

///|
test "PropertyList count, idx and indexOf follow member order" {
  let first = FakeItem::new("key1", "value1")
  let second = FakeItem::new("key2", "value2")
  let list = fake_list([first, second])
  assert_eq(list.count(), 2)
  assert_eq(
    list.idx(0).unwrap().fields.get("keyAttr"),
    Some(Json::string("key1")),
  )
  assert_eq(list.index_of(second), 1)
  assert_eq(list.index_of_key("key2"), 1)
  assert_eq(list.index_of_key("missing"), -1)
}

///|
test "PropertyList indexed callbacks receive position and list and each can stop" {
  let list = fake_list([
    FakeItem::new("a", "1"),
    FakeItem::new("b", "2"),
    FakeItem::new("c", "3"),
  ])
  let visited : Array[String] = []
  let counts : Array[Int32] = []
  let old_each : Array[String] = []
  list.each(fn(item) {
    match item.fields.get("keyAttr") {
      Some(Json::String(key)) => old_each.push(key)
      _ => ()
    }
  })
  assert_eq(old_each, ["a", "b", "c"])
  list.each_with_index(fn(item, index, owner) {
    counts.push(owner.count())
    match item.fields.get("keyAttr") {
      Some(Json::String(key)) => visited.push(key + ":" + index.to_string())
      _ => ()
    }
    index < 1
  })
  assert_eq(visited, ["a:0", "b:1"])
  assert_eq(counts, [3, 3])
  let filtered = list.filter_with_index(fn(item, index, owner) {
    owner.count() == 3 &&
    index != 1 &&
    item.fields.get("value") != Some(Json::string("3"))
  })
  assert_eq(filtered.length(), 1)
  assert_eq(filtered[0].fields.get("value"), Some(Json::string("1")))
  let found = list.find_with_index(fn(_item, index, owner) {
    owner.count() == 3 && index == 2
  })
  assert_true(found is Some(_))
  assert_eq(found.unwrap().fields.get("value"), Some(Json::string("3")))
  let positions = list.map_with_index(fn(_item, index, owner) {
    counts.push(owner.count())
    index
  })
  assert_eq(positions, [0, 1, 2])
  assert_eq(counts, [3, 3, 3, 3, 3])
  let sum : Int32 = list.reduce_with_index(
    fn(accumulator, _item, index, owner) {
      counts.push(owner.count())
      accumulator + index
    },
    0,
  )
  assert_eq(sum, 3)
  let empty = fake_list([])
  empty.each_with_index(fn(_item, _index, _owner) { true })
  assert_eq(
    empty.filter_with_index(fn(_item, _index, _owner) { true }).length(),
    0,
  )
  assert_true(empty.find_with_index(fn(_item, _index, _owner) { true }) is None)
  assert_eq(empty.meta().length(), 0)
  assert_eq(empty.meta(keys=["id"]).length(), 0)
}
