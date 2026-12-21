///|
/// Anything that can own a property: a `PropertyBase`, a `Property`, a list, or
/// a later collection type. The reference implementation links these objects
/// through a hidden `__parent` field; MoonBit represents the same chain with
/// this trait so later packages can join it without inheritance.
pub(open) trait PropertyOwner {
  fn owner_uid(Self) -> Int32
  fn owner_raw_parent(Self) -> &PropertyOwner?
  fn owner_set_parent(Self, &PropertyOwner?) -> Unit
  fn owner_is_list(Self) -> Bool
  fn owner_lookup(Self, String) -> Json?
  fn owner_variables(Self) -> &VariableSource?
  fn owner_remove_member(Self, &PropertyOwner) -> Unit
  fn owner_event_listeners(Self, String) -> Array[Json]
}

///|
/// A field of a serialised property. `value = None` corresponds to a missing
/// value and is omitted; `Json::null()` and `Json::boolean(false)` are kept.
pub struct JsonField {
  name : String
  value : Json?
  is_property_list : Bool
  serialise_as_plural : Bool
}

///|
pub fn JsonField::new(name : String, value : Json?) -> JsonField {
  { name, value, is_property_list: false, serialise_as_plural: false, }
}

///|
/// Declares a field whose value is a `PropertyList`; such a field loses one
/// trailing `s` when serialised unless the plural spelling must be kept.
pub fn JsonField::list(name : String, value : Json) -> JsonField {
  {
    name,
    value: Some(value),
    is_property_list: true,
    serialise_as_plural: false,
  }
}

///|
pub fn JsonField::plural_list(name : String, value : Json) -> JsonField {
  {
    name,
    value: Some(value),
    is_property_list: true,
    serialise_as_plural: true,
  }
}

///|
/// Base of every property: stores the underscored meta keys and the parent
/// pointer. A `PropertyBase` is a concrete value; `Property` and later types
/// compose it and implement `PropertyOwner`.
pub struct PropertyBase {
  uid : Int32
  meta_map : Map[String, Json]
  mut parent_ref : &PropertyOwner?
  extra : Map[String, Json]
}

///|
pub fn PropertyBase::empty() -> PropertyBase {
  { uid: next_uid(), meta_map: Map([]), parent_ref: None, extra: Map([]), }
}

///|
/// Builds the base from a definition. A missing value or a string carries no
/// metadata, matching the reference constructor.
pub fn PropertyBase::new(definition : Json?) -> PropertyBase {
  let base = PropertyBase::empty()
  base.apply_definition(definition)
  base
}

///|
/// Extracts underscored keys from `definition.info` when that is an object, or
/// from `definition` itself otherwise, and merges them into the stored meta.
pub fn PropertyBase::apply_definition(
  self : PropertyBase,
  definition : Json?,
) -> Unit {
  let source = match definition {
    None => return
    Some(Json::String(_)) => return
    Some(value) => definition_info_or_self(value)
  }
  match source {
    Json::Object(members) => {
      match members.get("_") {
        Some(Json::Object(meta)) =>
          meta.each(fn(key, value) { self.meta_map.set(key, value) })
        _ => ()
      }
      members.each(fn(key, value) {
        if property_is_meta(key) {
          self.meta_map.set(property_unprefix_meta(key), value)
        }
      })
    }
    _ => ()
  }
}

///|
/// Returns `value.info` when that is an object, otherwise `value` itself.
pub fn definition_info_or_self(value : Json) -> Json {
  match json_object_get(value, "info") {
    Some(inner) =>
      match inner {
        Json::Object(_) => inner
        _ => value
      }
    None => value
  }
}

///|
/// Returns all meta values, deep-copied. With `keys`, only the named entries are
/// returned; missing names are skipped.
pub fn PropertyBase::meta(
  self : PropertyBase,
  keys? : Array[String],
) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  match keys {
    None =>
      self.meta_map.each(fn(key, value) { result.set(key, clone_json(value)) })
    Some(names) =>
      for name in names {
        match self.meta_map.get(name) {
          Some(value) => result.set(name, clone_json(value))
          None => ()
        }
      }
  }
  result
}

///|
/// Stores one meta value. Primarily used by tests and by subclasses that merge
/// an already extracted meta object.
pub fn PropertyBase::set_meta(
  self : PropertyBase,
  key : String,
  value : Json,
) -> Unit {
  self.meta_map.set(key, value)
}

///|
/// Removes one metadata entry when a typed subtype represents that field
/// directly rather than through the generic underscore object.
pub fn PropertyBase::remove_meta(self : PropertyBase, key : String) -> Unit {
  self.meta_map.remove(key)
}

///|
/// Sets the raw parent without touching the parent's member list.
pub fn PropertyBase::set_parent(
  self : PropertyBase,
  parent : &PropertyOwner,
) -> Unit {
  self.parent_ref = Some(parent)
}

///|
/// Removes the raw parent link.
pub fn PropertyBase::clear_parent(self : PropertyBase) -> Unit {
  self.parent_ref = None
}

///|
/// Returns the raw parent, which may be a list.
pub fn PropertyBase::raw_parent(self : PropertyBase) -> &PropertyOwner? {
  self.parent_ref
}

///|
/// Returns the effective parent of any owner: a list parent is skipped in
/// favour of its owner, and a list without an owner stands in as the parent.
pub fn owner_parent(start : &PropertyOwner) -> &PropertyOwner? {
  match start.owner_raw_parent() {
    None => None
    Some(parent) =>
      if parent.owner_is_list() {
        match parent.owner_raw_parent() {
          Some(owner) => Some(owner)
          None => Some(parent)
        }
      } else {
        Some(parent)
      }
  }
}

///|
/// Visits the effective parent chain of any owner, nearest first. The last
/// parent (the one without a parent of its own) is skipped unless `with_root`
/// is true.
pub fn owner_for_each_parent(
  start : &PropertyOwner,
  iterator : (&PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  let mut current = owner_parent(start)
  while true {
    match current {
      None => break
      Some(parent) => {
        let grandparent = parent.owner_raw_parent()
        if grandparent is None && !with_root {
          break
        }
        iterator(parent)
        current = grandparent
      }
    }
  }
}

///|
/// Returns the nearest owner in the raw parent chain, starting with the
/// starting owner itself, for which `predicate` is true.
pub fn owner_find_parent_containing(
  start : &PropertyOwner,
  predicate : (&PropertyOwner) -> Bool,
) -> &PropertyOwner? {
  let mut current : &PropertyOwner? = Some(start)
  while true {
    match current {
      None => return None
      Some(owner) =>
        if predicate(owner) {
          return Some(owner)
        } else {
          current = owner.owner_raw_parent()
        }
    }
  }
  None
}

///|
/// Returns the nearest owner whose `key` field is truthy.
pub fn owner_find_parent_containing_key(
  start : &PropertyOwner,
  key : String,
) -> &PropertyOwner? {
  owner_find_parent_containing(start, fn(owner) {
    match owner.owner_lookup(key) {
      Some(value) => json_truthy(value)
      None => false
    }
  })
}

///|
/// Looks up `key` on the nearest owner that has a truthy value for it.
pub fn owner_find_in_parents(start : &PropertyOwner, key : String) -> Json? {
  match owner_find_parent_containing_key(start, key) {
    Some(owner) => owner.owner_lookup(key)
    None => None
  }
}

///|
/// Like `owner_find_in_parents`, but stops at the first owner accepted by
/// `predicate` instead of at the first one containing `key`.
pub fn owner_find_in_parents_with(
  start : &PropertyOwner,
  key : String,
  predicate : (&PropertyOwner) -> Bool,
) -> Json? {
  match owner_find_parent_containing(start, predicate) {
    Some(owner) => owner.owner_lookup(key)
    None => None
  }
}

///|
/// Returns the effective parent of this base.
pub fn PropertyBase::parent(self : PropertyBase) -> &PropertyOwner? {
  owner_parent(self)
}

///|
/// Visits the effective parent chain of this base, nearest first.
pub fn PropertyBase::for_each_parent(
  self : PropertyBase,
  iterator : (&PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  owner_for_each_parent(self, iterator, with_root~)
}

///|
/// Returns the nearest owner, starting with this base itself, accepted by
/// `predicate`.
pub fn PropertyBase::find_parent_containing(
  self : PropertyBase,
  predicate : (&PropertyOwner) -> Bool,
) -> &PropertyOwner? {
  owner_find_parent_containing(self, predicate)
}

///|
/// Returns the nearest owner whose `key` field is truthy.
pub fn PropertyBase::find_parent_containing_key(
  self : PropertyBase,
  key : String,
) -> &PropertyOwner? {
  owner_find_parent_containing_key(self, key)
}

///|
/// Looks up `key` on the nearest owner that has a truthy value for it.
pub fn PropertyBase::find_in_parents(
  self : PropertyBase,
  key : String,
) -> Json? {
  owner_find_in_parents(self, key)
}

///|
/// Like `find_in_parents`, but with an explicit stopping predicate.
pub fn PropertyBase::find_in_parents_with(
  self : PropertyBase,
  key : String,
  predicate : (&PropertyOwner) -> Bool,
) -> Json? {
  owner_find_in_parents_with(self, key, predicate)
}

///|
/// Returns whether `key` is a meta key: it must start with `_` and must not be
/// the bare `_` key.
pub fn property_is_meta(key : String) -> Bool {
  if key.length() == 0 || key == "_" {
    return false
  }
  match key.get(0) {
    Some(unit) => unit == 0x5F
    None => false
  }
}

///|
/// Removes every leading underscore from a meta key.
pub fn property_unprefix_meta(key : String) -> String {
  let mut index = 0
  while index < key.length() {
    match key.get(index) {
      Some(unit) => if unit == 0x5F { index += 1 } else { break }
      None => break
    }
  }
  key[index:].to_owned()
}

///|
/// Serialises an ordered list of fields, applying the plural rule: a list
/// stored under a key ending in `s` loses that `s` unless the field is declared
/// as plural. Missing values are dropped; false and null are preserved.
pub fn PropertyBase::serialize_fields(fields : Array[JsonField]) -> Json {
  let result : Map[String, Json] = Map([])
  for field in fields {
    match field.value {
      None => ()
      Some(value) => {
        let mut name = field.name
        if field.is_property_list &&
          !field.serialise_as_plural &&
          name.has_suffix("s") {
          name = name[0:name.length() - 1].to_owned()
        }
        result.set(name, value)
      }
    }
  }
  Json::object(result)
}

///|
/// Retains non-underscore fields that are not represented by a typed model.
pub fn PropertyBase::retain_extensions(
  self : PropertyBase,
  definition : Json,
  known_fields : Array[String],
) -> Unit {
  match definition {
    Json::Object(members) =>
      members.each(fn(key, value) {
        if !known_fields.contains(key) && !property_is_meta(key) {
          self.extra.set(key, clone_json(value))
        }
      })
    _ => ()
  }
}

///|
/// Serialises a bare base: metadata followed by retained extension fields.
pub fn PropertyBase::to_json(self : PropertyBase) -> Json {
  let fields : Array[JsonField] = []
  if self.meta_map.length() > 0 {
    let meta : Map[String, Json] = Map([])
    self.meta_map.each(fn(key, value) { meta.set(key, clone_json(value)) })
    fields.push(JsonField::new("_", Some(Json::object(meta))))
  }
  self.extra.each(fn(key, value) {
    fields.push(JsonField::new(key, Some(clone_json(value))))
  })
  PropertyBase::serialize_fields(fields)
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_uid(self) {
  self.uid
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_raw_parent(self) {
  self.parent_ref
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_set_parent(self, parent) {
  self.parent_ref = parent
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_is_list(_self) {
  false
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_lookup(_self, _key) {
  None
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_variables(_self) {
  None
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl PropertyOwner for PropertyBase with fn owner_remove_member(
  _self,
  _member,
) -> Unit {

}
