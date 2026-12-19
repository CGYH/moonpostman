///|
/// A minimal owner used to exercise the parent chain without later collection
/// types. It can act as a list node and carry arbitrary lookup values.
struct TestOwner {
  uid : Int32
  name_value : String
  list_flag : Bool
  mut parent_ref : &@property.PropertyOwner?
  values : Map[String, Json]
  mut variables_ref : &@property.VariableSource?
}

///|
fn TestOwner::new(name : String, list~ : Bool = false) -> TestOwner {
  {
    uid: @property.next_uid(),
    name_value: name,
    list_flag: list,
    parent_ref: None,
    values: Map([]),
    variables_ref: None,
  }
}

///|
fn TestOwner::with_value(
  self : TestOwner,
  key : String,
  value : Json,
) -> TestOwner {
  self.values.set(key, value)
  self
}

///|
fn TestOwner::with_variables(
  self : TestOwner,
  source : &@property.VariableSource,
) -> TestOwner {
  self.variables_ref = Some(source)
  self
}

///|
fn TestOwner::set_parent(
  self : TestOwner,
  parent : &@property.PropertyOwner,
) -> Unit {
  self.parent_ref = Some(parent)
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_uid(self) {
  self.uid
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_raw_parent(self) {
  self.parent_ref
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_set_parent(
  self,
  parent,
) {
  self.parent_ref = parent
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_is_list(self) {
  self.list_flag
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_lookup(self, key) {
  if key == "name" {
    Some(Json::string(self.name_value))
  } else {
    self.values.get(key)
  }
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_variables(self) {
  self.variables_ref
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
impl @property.PropertyOwner for TestOwner with fn owner_remove_member(
  _self,
  _target,
) -> Unit {

}

///|
fn same_owner(
  actual : &@property.PropertyOwner?,
  expected : &@property.PropertyOwner,
) -> Bool {
  match actual {
    Some(value) =>
      @property.PropertyOwner::owner_uid(value) ==
      @property.PropertyOwner::owner_uid(expected)
    None => false
  }
}

///|
fn owner_name(owner : &@property.PropertyOwner) -> String {
  match owner.owner_lookup("name") {
    Some(Json::String(name)) => name
    _ => ""
  }
}

///|
fn join_names(names : Array[String]) -> String {
  let builder = StringBuilder(capacity=32)
  for index, name in names {
    if index > 0 {
      builder.write_char(',')
    }
    builder.write_string(name)
  }
  builder.to_string()
}

///|
test "PropertyBase meta: extracts underscored keys from the definition" {
  let definition = Json::object({
    "_postman_one": Json::object({ "a": Json::string("b") }),
    "_postman_two": Json::string("something"),
    "_three": Json::null(),
    "_": Json::string("not meta"),
    "plain": Json::string("ignored"),
  })
  let base = @property.PropertyBase::new(Some(definition))
  let meta = base.meta()
  assert_eq(meta.length(), 3)
  assert_eq(
    meta.get("postman_one"),
    Some(Json::object({ "a": Json::string("b") })),
  )
  assert_eq(meta.get("postman_two"), Some(Json::string("something")))
  assert_eq(meta.get("three"), Some(Json::null()))
  assert_eq(meta.get("plain"), None)
  assert_eq(meta.contains(""), false)
}

///|
test "PropertyBase meta: picks only the requested keys" {
  let base = @property.PropertyBase::new(
    Some(
      Json::object({
        "_postman_one": Json::object({ "a": Json::string("b") }),
        "_postman_two": Json::string("something"),
        "_three": Json::null(),
      }),
    ),
  )
  let picked = base.meta(keys=["postman_one"])
  assert_eq(picked.length(), 1)
  assert_eq(
    picked.get("postman_one"),
    Some(Json::object({ "a": Json::string("b") })),
  )
  assert_eq(picked.contains("postman_two"), false)
  assert_eq(picked.contains("three"), false)
}

///|
test "PropertyBase meta: appears under the underscore key in to_json" {
  let base = @property.PropertyBase::new(
    Some(
      Json::object({
        "_postman_one": Json::number(1),
        "_postman_two": Json::string("two"),
      }),
    ),
  )
  let json = base.to_json()
  assert_true(@property.json_object_has(json, "_"))
  match @property.json_object_get(json, "_") {
    Some(Json::Object(meta)) => {
      assert_eq(meta.get("postman_one"), Some(Json::number(1)))
      assert_eq(meta.get("postman_two"), Some(Json::string("two")))
    }
    _ => abort("expected an underscore meta object")
  }
}

///|
test "PropertyBase meta: reads from info when info is an object" {
  let base = @property.PropertyBase::new(
    Some(
      Json::object({
        "info": Json::object({ "_postman_id": Json::string("id-from-info") }),
        "_root_key": Json::string("ignored"),
      }),
    ),
  )
  assert_eq(base.meta().get("postman_id"), Some(Json::string("id-from-info")))
  assert_eq(base.meta().contains("root_key"), false)
}

///|
test "PropertyBase meta: falls back to the root when info is not an object" {
  let base = @property.PropertyBase::new(
    Some(
      Json::object({
        "info": Json::string("not an object"),
        "_root_key": Json::string("kept"),
      }),
    ),
  )
  assert_eq(base.meta().get("root_key"), Some(Json::string("kept")))
}

///|
test "PropertyBase meta: missing and string definitions carry no meta" {
  assert_eq(@property.PropertyBase::new(None).meta().length(), 0)
  assert_eq(
    @property.PropertyBase::new(Some(Json::string("plain string")))
    .meta()
    .length(),
    0,
  )
  assert_eq(@property.PropertyBase::new(Some(Json::null())).meta().length(), 0)
}

///|
test "PropertyBase meta: underscore rules" {
  assert_false(@property.property_is_meta("_"))
  assert_false(@property.property_is_meta(""))
  assert_false(@property.property_is_meta("key"))
  assert_true(@property.property_is_meta("_key"))
  assert_true(@property.property_is_meta("__key"))
  assert_eq(@property.property_unprefix_meta("_key"), "key")
  assert_eq(@property.property_unprefix_meta("__key"), "key")
  assert_eq(@property.property_unprefix_meta("key"), "key")
}

///|
test "PropertyBase meta: merges into existing meta values" {
  let base = @property.PropertyBase::empty()
  base.set_meta("alpha", Json::string("old"))
  base.set_meta("beta", Json::string("kept"))
  base.apply_definition(Some(Json::object({ "_alpha": Json::string("new") })))
  let meta = base.meta()
  assert_eq(meta.get("alpha"), Some(Json::string("new")))
  assert_eq(meta.get("beta"), Some(Json::string("kept")))
}

///|
test "PropertyBase meta: returned maps are deep copies" {
  let base = @property.PropertyBase::empty()
  base.set_meta("nested", Json::object({ "a": Json::string("b") }))
  let first = base.meta()
  first.get("nested").unwrap() |> ignore
  let nested = first.get("nested").unwrap()
  match nested {
    Json::Object(members) => members.set("a", Json::string("changed"))
    _ => ()
  }
  let second = base.meta()
  assert_eq(
    second.get("nested"),
    Some(Json::object({ "a": Json::string("b") })),
  )
}

///|
test "PropertyBase setParent stores and overwrites the raw parent" {
  let base = @property.PropertyBase::empty()
  let parent = TestOwner::new("parent")
  base.set_parent(parent)
  assert_true(same_owner(base.raw_parent(), parent))
  let replacement = TestOwner::new("replacement")
  base.set_parent(replacement)
  assert_true(same_owner(base.raw_parent(), replacement))
}

///|
test "PropertyBase parent returns the raw parent and None when unset" {
  let base = @property.PropertyBase::empty()
  assert_true(base.parent() is None)
  let parent = TestOwner::new("parent").with_value("p", Json::boolean(true))
  base.set_parent(parent)
  match base.parent() {
    Some(owner) => assert_eq(owner.owner_lookup("p"), Some(Json::boolean(true)))
    None => abort("expected a parent")
  }
}

///|
test "PropertyBase parent skips a list parent to its owner" {
  let root = TestOwner::new("root").with_value("g", Json::boolean(true))
  let list = TestOwner::new("list", list=true)
  list.set_parent(root)
  let base = @property.PropertyBase::empty()
  base.set_parent(list)
  match base.parent() {
    Some(owner) => assert_eq(owner.owner_lookup("g"), Some(Json::boolean(true)))
    None => abort("expected the list owner")
  }
}

///|
test "PropertyBase parent returns the list when the list has no owner" {
  let list = TestOwner::new("list", list=true).with_value(
    "p",
    Json::boolean(true),
  )
  let base = @property.PropertyBase::empty()
  base.set_parent(list)
  match base.parent() {
    Some(owner) => assert_eq(owner.owner_lookup("p"), Some(Json::boolean(true)))
    None => abort("expected the list itself")
  }
}

///|
test "PropertyBase forEachParent visits nearest first without the root" {
  let root = TestOwner::new("root")
  let parent = TestOwner::new("F2")
  parent.set_parent(root)
  let grandparent = TestOwner::new("F2.F3")
  grandparent.set_parent(parent)
  let base = @property.PropertyBase::empty()
  base.set_parent(grandparent)
  let names : Array[String] = []
  base.for_each_parent(fn(owner) { names.push(owner_name(owner)) })
  assert_eq(join_names(names), "F2.F3,F2")
}

///|
test "PropertyBase forEachParent includes the root when requested" {
  let root = TestOwner::new("multi-level-folders-v2")
  let parent = TestOwner::new("F2")
  parent.set_parent(root)
  let grandparent = TestOwner::new("F2.F3")
  grandparent.set_parent(parent)
  let base = @property.PropertyBase::empty()
  base.set_parent(grandparent)
  let names : Array[String] = []
  base.for_each_parent(
    fn(owner) { names.push(owner_name(owner)) },
    with_root=true,
  )
  assert_eq(join_names(names), "F2.F3,F2,multi-level-folders-v2")
}

///|
test "PropertyBase findInParents looks up the nearest truthy value" {
  let grandparent = TestOwner::new("great-grandparent").with_value(
    "value",
    Json::string("yo1"),
  )
  let parent = TestOwner::new("parent").with_value("value", Json::string("yo2"))
  parent.set_parent(grandparent)
  let base = @property.PropertyBase::empty()
  base.set_parent(parent)
  assert_eq(base.find_in_parents("value"), Some(Json::string("yo2")))
  assert_eq(base.find_in_parents("missing"), None)
}

///|
test "PropertyBase findInParents finds a value stored on the receiver" {
  let property = @property.Property::empty()
  let _ = property.set_field("value", Json::string("local"))
  assert_eq(property.find_in_parents("value"), Some(Json::string("local")))
}

///|
test "PropertyBase findParentContaining returns the receiver when it has the value" {
  let owner = TestOwner::new("self").with_value("value", Json::string("yo2"))
  let base = @property.PropertyBase::empty()
  base.set_parent(owner)
  assert_true(same_owner(base.find_parent_containing_key("value"), owner))
}

///|
test "PropertyBase findParentContaining returns None when nothing matches" {
  let owner = TestOwner::new("empty")
  let base = @property.PropertyBase::empty()
  base.set_parent(owner)
  assert_true(base.find_parent_containing_key("value") is None)
}

///|
test "PropertyBase findParentContaining walks the raw chain including lists" {
  let root = TestOwner::new("root").with_value("value", Json::string("yo1"))
  let parent = TestOwner::new("list", list=true)
  parent.set_parent(root)
  let base = @property.PropertyBase::empty()
  base.set_parent(parent)
  assert_true(same_owner(base.find_parent_containing_key("value"), root))
}

///|
test "PropertyBase customizer takes priority over field existence" {
  let grandparent = TestOwner::new("great-grandparent").with_value(
    "value",
    Json::string("yo1"),
  )
  let parent = TestOwner::new("parent").with_value("value", Json::string("yo2"))
  parent.set_parent(grandparent)
  let base = @property.PropertyBase::empty()
  base.set_parent(parent)
  let found = base.find_parent_containing(fn(owner) {
    match owner.owner_lookup("value") {
      Some(Json::String(text)) => text == "yo1"
      _ => false
    }
  })
  assert_true(same_owner(found, grandparent))
  assert_eq(
    base.find_in_parents_with("value", fn(owner) {
      match owner.owner_lookup("value") {
        Some(Json::String(text)) => text == "yo1"
        _ => false
      }
    }),
    Some(Json::string("yo1")),
  )
}

///|
test "PropertyBase customizer can stop by position instead of value" {
  let root = TestOwner::new("root")
  let great_grandparent = TestOwner::new("great-great-grandparent").with_value(
    "value",
    Json::string("yo1"),
  )
  great_grandparent.set_parent(root)
  let grandparent = TestOwner::new("great-grandparent")
  grandparent.set_parent(great_grandparent)
  let parent = TestOwner::new("parent")
  parent.set_parent(grandparent)
  let base = @property.PropertyBase::empty()
  base.set_parent(parent)
  let mut visited = 0
  let found = base.find_parent_containing(fn(_owner) {
    visited += 1
    visited >= 3
  })
  assert_true(same_owner(found, grandparent))
  visited = 0
  assert_eq(
    base.find_in_parents_with("value", fn(_owner) {
      visited += 1
      visited >= 4
    }),
    Some(Json::string("yo1")),
  )
}

///|
test "PropertyBase customizer returning false yields None" {
  let owner = TestOwner::new("owner").with_value("value", Json::string("yo1"))
  let base = @property.PropertyBase::empty()
  base.set_parent(owner)
  assert_true(base.find_parent_containing(fn(_owner) { false }) is None)
  assert_eq(base.find_in_parents_with("value", fn(_owner) { false }), None)
}

///|
test "PropertyBase toJSON omits missing fields and keeps false and null" {
  let fields = [
    @property.JsonField::new("missing", None),
    @property.JsonField::new("false", Some(Json::boolean(false))),
    @property.JsonField::new("null", Some(Json::null())),
    @property.JsonField::new("text", Some(Json::string("value"))),
  ]
  let json = @property.PropertyBase::serialize_fields(fields)
  assert_false(@property.json_object_has(json, "missing"))
  assert_eq(
    @property.json_object_get(json, "false"),
    Some(Json::boolean(false)),
  )
  assert_eq(@property.json_object_get(json, "null"), Some(Json::null()))
  assert_eq(
    @property.json_object_get(json, "text"),
    Some(Json::string("value")),
  )
}

///|
test "PropertyBase toJSON applies the plural rule to list fields" {
  let fields = [
    @property.JsonField::list("variables", Json::array([])),
    @property.JsonField::list("items", Json::array([])),
    @property.JsonField::plural_list("headers", Json::array([])),
    @property.JsonField::list("id", Json::array([])),
  ]
  let json = @property.PropertyBase::serialize_fields(fields)
  assert_true(@property.json_object_has(json, "variable"))
  assert_false(@property.json_object_has(json, "variables"))
  assert_true(@property.json_object_has(json, "item"))
  assert_false(@property.json_object_has(json, "items"))
  assert_true(@property.json_object_has(json, "headers"))
  assert_false(@property.json_object_has(json, "header"))
  assert_true(@property.json_object_has(json, "id"))
}

///|
test "PropertyBase empty toJSON is an empty object" {
  assert_eq(@property.PropertyBase::empty().to_json(), Json::object({}))
}
