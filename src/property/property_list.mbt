///|
/// Error raised by list operations that cannot complete.
pub suberror PropertyListError {
  UpdateUnsupported
}

///|
/// Per-list index and lookup configuration. The reference implementation reads
/// these flags from the member type's static properties; the typed API makes
/// them explicit so a list has no hidden constructor metadata.
pub struct ListOptions {
  index_key : String
  case_insensitive : Bool
  allows_multiple_values : Bool
  sanitize_keys : Bool
  /// Returned by `to_string` when no `unparse` is installed. The default models
  /// the reference `Object` constructor; set it to "" for a null constructor.
  to_string_fallback : String
}

///|
pub fn ListOptions::new(
  index_key~ : String = "id",
  case_insensitive~ : Bool = false,
  allows_multiple_values~ : Bool = false,
  sanitize_keys~ : Bool = false,
  to_string_fallback~ : String = "[object Object]",
) -> ListOptions {
  {
    index_key,
    case_insensitive,
    allows_multiple_values,
    sanitize_keys,
    to_string_fallback,
  }
}

///|
/// A member of a `PropertyList`. Every member is also a `PropertyOwner`, so the
/// list can maintain parent links and move members between lists.
pub(open) trait PropertyItem: PropertyOwner {
  fn item_index_value(Self, String) -> String?
  fn item_value(Self) -> Json
  fn item_json(Self) -> Json
  fn item_disabled(Self) -> Bool
  fn item_supports_update(Self) -> Bool
  fn item_update(Self, Self) -> Unit
}

///|
/// An ordered list of properties indexed by a configurable key. The reference
/// map is rebuilt from `members` after every change, so the two can never
/// disagree.
pub struct PropertyList[T] {
  uid : Int32
  mut parent_ref : &PropertyOwner?
  members : Array[T]
  reference : Map[String, Array[T]]
  reference_override : Map[String, T]
  options : ListOptions
  mut unparse : ((Array[T]) -> String)?
}

///|
pub fn[T : PropertyItem] PropertyList::new(
  parent? : &PropertyOwner,
  options? : ListOptions,
  populate? : Array[T],
) -> PropertyList[T] {
  let list = {
    uid: next_uid(),
    parent_ref: parent,
    members: [],
    reference: Map([]),
    reference_override: Map([]),
    options: match options {
      Some(value) => value
      None => ListOptions::new()
    },
    unparse: None,
  }
  match populate {
    Some(items) => list.populate(items)
    None => ()
  }
  list
}

///|
pub fn[T] PropertyList::set_parent(
  self : PropertyList[T],
  parent : &PropertyOwner,
) -> Unit {
  self.parent_ref = Some(parent)
}

///|
pub fn[T] PropertyList::clear_parent(self : PropertyList[T]) -> Unit {
  self.parent_ref = None
}

///|
pub fn[T] PropertyList::options(self : PropertyList[T]) -> ListOptions {
  self.options
}

///|
fn[T] PropertyList::normalized_key(
  self : PropertyList[T],
  key : String,
) -> String {
  if self.options.case_insensitive {
    key.to_lower()
  } else {
    key
  }
}

///|
/// Recomputes the reference map from the member order. Call after every
/// mutation so `reference` and `members` stay consistent.
fn[T : PropertyItem] PropertyList::rebuild_reference(
  self : PropertyList[T],
) -> Unit {
  self.reference.clear()
  self.reference_override.clear()
  for item in self.members {
    match item.item_index_value(self.options.index_key) {
      Some(raw) =>
        if raw.length() > 0 {
          let key = self.normalized_key(raw)
          match self.reference.get(key) {
            Some(values) => values.push(item)
            None => self.reference.set(key, [item])
          }
        }
      None => ()
    }
  }
}

///|
pub fn[T : PropertyItem] PropertyList::index_of(
  self : PropertyList[T],
  item : T,
) -> Int32 {
  let mut index = 0
  while index < self.members.length() {
    if PropertyOwner::owner_uid(self.members[index]) ==
      PropertyOwner::owner_uid(item) {
      return index
    }
    index += 1
  }
  -1
}

///|
pub fn[T : PropertyItem] PropertyList::index_of_key(
  self : PropertyList[T],
  key : String,
) -> Int32 {
  match self.one(key) {
    Some(item) => self.index_of(item)
    None => -1
  }
}

///|
fn[T : PropertyItem] PropertyList::prepare_insert(
  self : PropertyList[T],
  item : T,
) -> Unit {
  match PropertyOwner::owner_raw_parent(item) {
    Some(old_parent) =>
      if old_parent.owner_is_list() && old_parent.owner_uid() != self.uid {
        old_parent.owner_remove_member(item)
      }
    None => ()
  }
  let duplicate = self.index_of(item)
  if duplicate >= 0 {
    let _ = self.members.remove(duplicate)
  }
  PropertyOwner::owner_set_parent(item, Some(self))
}

///|
fn[T : PropertyItem] PropertyList::insert_before_opt(
  self : PropertyList[T],
  item : T,
  before : T?,
) -> Unit {
  self.prepare_insert(item)
  let position = match before {
    Some(reference) => self.index_of(reference)
    None => -1
  }
  if position >= 0 && position <= self.members.length() {
    self.members.insert(position, item)
  } else {
    self.members.push(item)
  }
  self.rebuild_reference()
}

///|
/// Inserts an item before `before`, or at the end when the reference is absent
/// or no longer present.
pub fn[T : PropertyItem] PropertyList::insert(
  self : PropertyList[T],
  item : T,
  before? : T,
) -> Unit {
  self.insert_before_opt(item, before)
}

///|
/// Inserts an item before the member stored under `key`; an unknown key falls
/// back to appending.
pub fn[T : PropertyItem] PropertyList::insert_before_key(
  self : PropertyList[T],
  item : T,
  key : String,
) -> Unit {
  let target = self.members.get(self.index_of_key(key))
  self.insert_before_opt(item, target)
}

///|
/// Inserts an item after `after`; when the reference is absent, falls back to
/// the beginning, matching `insert(item, idx(indexOf(after) + 1))`.
pub fn[T : PropertyItem] PropertyList::insert_after(
  self : PropertyList[T],
  item : T,
  after? : T,
) -> Unit {
  let target = match after {
    Some(reference) => self.members.get(self.index_of(reference) + 1)
    None => self.members.get(0)
  }
  self.insert_before_opt(item, target)
}

///|
pub fn[T : PropertyItem] PropertyList::insert_after_key(
  self : PropertyList[T],
  item : T,
  key : String,
) -> Unit {
  let position = self.index_of_key(key) + 1
  let target = self.members.get(position)
  self.insert_before_opt(item, target)
}

///|
pub fn[T : PropertyItem] PropertyList::append(
  self : PropertyList[T],
  item : T,
) -> Unit {
  self.insert(item)
}

///|
pub fn[T : PropertyItem] PropertyList::prepend(
  self : PropertyList[T],
  item : T,
) -> Unit {
  self.insert_before_opt(item, self.members.get(0))
}

///|
pub fn[T : PropertyItem] PropertyList::add(
  self : PropertyList[T],
  item : T,
) -> Unit {
  self.insert(item)
}

///|
pub fn[T : PropertyItem] PropertyList::add_optional(
  self : PropertyList[T],
  item : T?,
) -> Unit {
  match item {
    Some(value) => self.insert(value)
    None => ()
  }
}

///|
/// Adds a new member or updates the existing one with the same index value.
/// Returns true when a member was added, false when one was updated.
pub fn[T : PropertyItem] PropertyList::upsert(
  self : PropertyList[T],
  item : T,
) -> Bool raise PropertyListError {
  let index = item.item_index_value(self.options.index_key)
  match index {
    Some(key) =>
      match self.one(key) {
        Some(existing) => {
          if !existing.item_supports_update() {
            raise PropertyListError::UpdateUnsupported
          }
          existing.item_update(item)
          false
        }
        None => {
          self.add(item)
          true
        }
      }
    None => {
      self.add(item)
      true
    }
  }
}

///|
/// Removes every member accepted by `matches`, detaching it from this list, then
/// rebuilds the index once.
fn[T : PropertyItem] PropertyList::remove_matching(
  self : PropertyList[T],
  matches : (T) -> Bool,
) -> Unit {
  let mut index = self.members.length() - 1
  while index >= 0 {
    let item = self.members[index]
    if matches(item) {
      let _ = self.members.remove(index)
      PropertyOwner::owner_set_parent(item, None)
    }
    index -= 1
  }
  self.rebuild_reference()
}

///|
pub fn[T : PropertyItem] PropertyList::remove_key(
  self : PropertyList[T],
  key : String,
) -> Unit {
  let target = self.normalized_key(key)
  let index_key = self.options.index_key
  let case_insensitive = self.options.case_insensitive
  self.remove_matching(fn(item) {
    match item.item_index_value(index_key) {
      Some(raw) =>
        (if case_insensitive { raw.to_lower() } else { raw }) == target
      None => false
    }
  })
}

///|
pub fn[T : PropertyItem] PropertyList::remove_item(
  self : PropertyList[T],
  item : T,
) -> Unit {
  let target = PropertyOwner::owner_uid(item)
  self.remove_matching(fn(candidate) {
    PropertyOwner::owner_uid(candidate) == target
  })
}

///|
pub fn[T : PropertyItem] PropertyList::remove_if(
  self : PropertyList[T],
  predicate : (T) -> Bool,
) -> Unit {
  self.remove_matching(predicate)
}

///|
pub fn[T : PropertyItem] PropertyList::clear(self : PropertyList[T]) -> Unit {
  for item in self.members {
    PropertyOwner::owner_set_parent(item, None)
  }
  self.members.clear()
  self.reference.clear()
}

///|
pub fn[T : PropertyItem] PropertyList::populate(
  self : PropertyList[T],
  items : Array[T],
) -> Unit {
  for item in items {
    self.add(item)
  }
}

///|
pub fn[T : PropertyItem] PropertyList::repopulate(
  self : PropertyList[T],
  items : Array[T],
) -> Unit {
  self.clear()
  self.populate(items)
}

///|
pub fn[T : PropertyItem] PropertyList::assimilate(
  self : PropertyList[T],
  source : PropertyList[T],
  prune~ : Bool = false,
) -> Unit raise PropertyListError {
  self.assimilate_members(source.members, prune~)
}

///|
pub fn[T : PropertyItem] PropertyList::assimilate_members(
  self : PropertyList[T],
  members : Array[T],
  prune~ : Bool = false,
) -> Unit raise PropertyListError {
  let source_keys : Map[String, Bool] = Map([])
  for item in members {
    match item.item_index_value(self.options.index_key) {
      Some(raw) =>
        if raw.length() > 0 {
          let _ = self.upsert(item)
          source_keys.set(self.normalized_key(raw), true)
        }
      None => ()
    }
  }
  if prune {
    let keys : Array[String] = []
    self.reference.each(fn(key, _values) { keys.push(key) })
    for key in keys {
      if !source_keys.contains(key) {
        self.remove_key(key)
      }
    }
  }
}

///|
pub fn[T] PropertyList::all(self : PropertyList[T]) -> Array[T] {
  self.members.copy()
}

///|
/// Pins the reference returned by `one` for a normalized key. This mirrors
/// VariableList.oneNormalizedVariable writing the earlier enabled duplicate
/// back into its reference map; any list mutation rebuild clears the pin.
pub fn[T] PropertyList::pin_reference(
  self : PropertyList[T],
  key : String,
  item : T,
) -> Unit {
  self.reference_override.set(self.normalized_key(key), item)
}

///|
pub fn[T : PropertyItem] PropertyList::one(
  self : PropertyList[T],
  key : String,
) -> T? {
  let normalized = self.normalized_key(key)
  match self.reference_override.get(normalized) {
    Some(item) => return Some(item)
    None => ()
  }
  let mut index = self.members.length() - 1
  while index >= 0 {
    match self.members[index].item_index_value(self.options.index_key) {
      Some(value) if self.normalized_key(value) == normalized =>
        return Some(self.members[index])
      _ => ()
    }
    index -= 1
  }
  None
}

///|
pub fn[T : PropertyItem] PropertyList::get(
  self : PropertyList[T],
  key : String,
) -> Json? {
  match self.one(key) {
    Some(item) => Some(item.item_value())
    None => None
  }
}

///|
pub fn[T] PropertyList::each(
  self : PropertyList[T],
  iterator : (T) -> Unit,
) -> Unit {
  for item in self.members {
    iterator(item)
  }
}

///|
pub fn[T] PropertyList::filter(
  self : PropertyList[T],
  rule : (T) -> Bool,
) -> Array[T] {
  let result : Array[T] = []
  for item in self.members {
    if rule(item) {
      result.push(item)
    }
  }
  result
}

///|
pub fn[T] PropertyList::find(self : PropertyList[T], rule : (T) -> Bool) -> T? {
  for item in self.members {
    if rule(item) {
      return Some(item)
    }
  }
  None
}

///|
pub fn[T, R] PropertyList::map(
  self : PropertyList[T],
  iterator : (T) -> R,
) -> Array[R] {
  let result : Array[R] = []
  for item in self.members {
    result.push(iterator(item))
  }
  result
}

///|
pub fn[T, R] PropertyList::reduce(
  self : PropertyList[T],
  iterator : (R, T) -> R,
  accumulator : R,
) -> R {
  let mut result = accumulator
  for item in self.members {
    result = iterator(result, item)
  }
  result
}

///|
pub fn[T] PropertyList::count(self : PropertyList[T]) -> Int32 {
  self.members.length().to_int()
}

///|
pub fn[T] PropertyList::idx(self : PropertyList[T], index : Int32) -> T? {
  if index < 0 {
    return None
  }
  self.members.get(index)
}

///|
pub fn[T : PropertyItem] PropertyList::has_key(
  self : PropertyList[T],
  key : String,
) -> Bool {
  self.one(key) is Some(_)
}

///|
pub fn[T : PropertyItem] PropertyList::has_item(
  self : PropertyList[T],
  item : T,
) -> Bool {
  self.index_of(item) >= 0
}

///|
/// Checks whether the value associated with `key` equals `value`. Multiple
/// values are all inspected; without a value this is `has_key`.
pub fn[T : PropertyItem] PropertyList::has_value(
  self : PropertyList[T],
  key : String,
  value : Json,
) -> Bool {
  let normalized = self.normalized_key(key)
  match self.reference.get(normalized) {
    None => false
    Some(values) =>
      if self.options.allows_multiple_values {
        for item in values {
          if item.item_value() == value {
            return true
          }
        }
        false
      } else {
        match values.get(values.length() - 1) {
          Some(item) => item.item_value() == value
          None => false
        }
      }
  }
}

///|
/// Typed indexed iteration with the reference false short-circuit. The old
/// `each` closure remains available for callers that only need the member.
pub fn[T] PropertyList::each_with_index(
  self : PropertyList[T],
  iterator : (T, Int32, PropertyList[T]) -> Bool,
) -> Unit {
  let mut index = 0
  while index < self.members.length() {
    let item = self.members[index]
    if !iterator(item, index, self) {
      break
    }
    index += 1
  }
}

///|
pub fn[T] PropertyList::filter_with_index(
  self : PropertyList[T],
  rule : (T, Int32, PropertyList[T]) -> Bool,
) -> Array[T] {
  let result : Array[T] = []
  let mut index = 0
  while index < self.members.length() {
    let item = self.members[index]
    if rule(item, index, self) {
      result.push(item)
    }
    index += 1
  }
  result
}

///|
pub fn[T] PropertyList::find_with_index(
  self : PropertyList[T],
  rule : (T, Int32, PropertyList[T]) -> Bool,
) -> T? {
  let mut index = 0
  while index < self.members.length() {
    let item = self.members[index]
    if rule(item, index, self) {
      return Some(item)
    }
    index += 1
  }
  None
}

///|
pub fn[T, R] PropertyList::map_with_index(
  self : PropertyList[T],
  iterator : (T, Int32, PropertyList[T]) -> R,
) -> Array[R] {
  let result : Array[R] = []
  let mut index = 0
  while index < self.members.length() {
    result.push(iterator(self.members[index], index, self))
    index += 1
  }
  result
}

///|
pub fn[T, R] PropertyList::reduce_with_index(
  self : PropertyList[T],
  iterator : (R, T, Int32, PropertyList[T]) -> R,
  accumulator : R,
) -> R {
  let mut result = accumulator
  let mut index = 0
  while index < self.members.length() {
    result = iterator(result, self.members[index], index, self)
    index += 1
  }
  result
}

///|
/// Lists have no own definition metadata; the typed equivalent of the
/// inherited PropertyBase meta accessor is an empty map.
pub fn[T] PropertyList::meta(
  self : PropertyList[T],
  keys? : Array[String],
) -> Map[String, Json] {
  let _ = self
  let _ = keys
  let result : Map[String, Json] = Map([])
  result
}

///|
/// Returns the effective parent of a list (skipping an intermediate list owner),
/// matching the PropertyBase parent chain contract.
pub fn[T : PropertyItem] PropertyList::parent(
  self : PropertyList[T],
) -> &PropertyOwner? {
  owner_parent(self)
}

///|
pub fn[T : PropertyItem] PropertyList::for_each_parent(
  self : PropertyList[T],
  iterator : (&PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  owner_for_each_parent(self, iterator, with_root~)
}

///|
pub fn[T : PropertyItem] PropertyList::find_in_parents(
  self : PropertyList[T],
  key : String,
) -> Json? {
  owner_find_in_parents(self, key)
}

///|
pub fn[T : PropertyItem] PropertyList::find_parent_containing(
  self : PropertyList[T],
  predicate : (&PropertyOwner) -> Bool,
) -> &PropertyOwner? {
  owner_find_parent_containing(self, predicate)
}

///|
pub fn[T] PropertyList::each_parent(
  self : PropertyList[T],
  iterator : (&PropertyOwner, &PropertyOwner?) -> Unit,
) -> Unit {
  let mut parent = self.parent_ref
  let mut previous : &PropertyOwner? = None
  while true {
    match parent {
      None => break
      Some(owner) => {
        iterator(owner, previous)
        previous = Some(owner)
        parent = owner.owner_raw_parent()
      }
    }
  }
}

///|
pub fn[T : PropertyItem] PropertyList::to_object(
  self : PropertyList[T],
  exclude_disabled~ : Bool = false,
  case_sensitive~ : Bool = false,
  multi_value~ : Bool = false,
  sanitize_keys~ : Bool = false,
) -> Map[String, Json] {
  let result : Map[String, Json] = Map([])
  let sensitive = !self.options.case_insensitive || case_sensitive
  let multivalue = self.options.allows_multiple_values || multi_value
  let sanitise = self.options.sanitize_keys || sanitize_keys
  for list_item in self.members {
    if exclude_disabled && list_item.item_disabled() {
      continue
    }
    let raw_key = match list_item.item_index_value(self.options.index_key) {
      Some(value) => value
      None => continue
    }
    if sanitise && raw_key.length() == 0 {
      continue
    }
    let key = if sensitive { raw_key } else { raw_key.to_lower() }
    let value = list_item.item_value()
    if multivalue && result.contains(key) {
      let combined : Array[Json] = []
      match result.get(key) {
        Some(existing) =>
          match existing {
            Json::Array(items) =>
              for item in items {
                combined.push(item)
              }
            _ => combined.push(existing)
          }
        None => ()
      }
      combined.push(value)
      result.set(key, Json::array(combined))
    } else {
      result.set(key, value)
    }
  }
  result
}

///|
pub fn[T] PropertyList::set_unparse(
  self : PropertyList[T],
  unparse : (Array[T]) -> String,
) -> Unit {
  self.unparse = Some(unparse)
}

///|
pub fn[T] PropertyList::to_string(self : PropertyList[T]) -> String {
  match self.unparse {
    Some(unparse) => unparse(self.members)
    None => self.options.to_string_fallback
  }
}

///|
pub fn[T : PropertyItem] PropertyList::to_json(self : PropertyList[T]) -> Json {
  let items : Array[Json] = []
  for list_item in self.members {
    items.push(list_item.item_json())
  }
  Json::array(items)
}

///|
pub fn[T] PropertyList::reference_values(
  self : PropertyList[T],
  key : String,
) -> Array[T] {
  match self.reference.get(self.normalized_key(key)) {
    Some(values) => values.copy()
    None => []
  }
}

///|
pub fn[T] PropertyList::reference_count(
  self : PropertyList[T],
  key : String,
) -> Int32 {
  match self.reference.get(self.normalized_key(key)) {
    Some(values) => values.length().to_int()
    None => 0
  }
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_uid(
  self,
) {
  self.uid
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_raw_parent(
  self,
) {
  self.parent_ref
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_set_parent(
  self,
  parent,
) {
  self.parent_ref = parent
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_is_list(
  _self,
) {
  true
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_lookup(
  _self,
  _key,
) {
  None
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_variables(
  _self,
) {
  None
}

///|
pub impl[T : PropertyItem] PropertyOwner for PropertyList[T] with fn owner_remove_member(
  self,
  target,
) {
  let target_uid = target.owner_uid()
  self.remove_matching(fn(item) { PropertyOwner::owner_uid(item) == target_uid })
}
