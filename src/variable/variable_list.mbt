///|
/// A variable-aware view over the already tested generic property list.
pub struct VariableList {
  items : @property.PropertyList[Variable]
}

///|
pub fn VariableList::new(
  parent? : &@property.PropertyOwner,
  values? : Array[Json],
) -> VariableList {
  let entries : Array[Variable] = []
  match values {
    Some(definitions) =>
      for definition in definitions {
        entries.push(Variable::new(Some(definition)))
      }
    None => ()
  }
  VariableList::from_variables(entries, parent?)
}

///|
pub fn VariableList::from_variables(
  values : Array[Variable],
  parent? : &@property.PropertyOwner,
) -> VariableList {
  {
    items: @property.PropertyList::new(
      parent?,
      options=@property.ListOptions::new(
        index_key="key",
        allows_multiple_values=true,
      ),
      populate=values,
    ),
  }
}

///|
pub fn VariableList::from_list(
  values : Array[VariableValue],
  parent? : &@property.PropertyOwner,
) -> VariableList {
  let entries : Array[Variable] = []
  for value in values {
    match value {
      Value(definition) => entries.push(Variable::new(Some(definition)))
      Undefined => entries.push(Variable::empty())
    }
  }
  VariableList::from_variables(entries, parent?)
}

///|
pub fn VariableList::inner(
  self : VariableList,
) -> @property.PropertyList[Variable] {
  self.items
}

///|
pub fn VariableList::count(self : VariableList) -> Int32 {
  self.items.count()
}

///|
pub fn VariableList::all(self : VariableList) -> Array[Variable] {
  self.items.all()
}

///|
pub fn VariableList::idx(self : VariableList, index : Int32) -> Variable? {
  self.items.idx(index)
}

///|
pub fn VariableList::one(self : VariableList, key : String) -> Variable? {
  self.items.one(key)
}

///|
pub fn VariableList::has(self : VariableList, key : String) -> Bool {
  let entries = self.items.reference_values(key)
  for entry in entries {
    if !entry.disabled() {
      return true
    }
  }
  false
}

///|
/// Returns the last enabled duplicate, or the final disabled entry when no
/// enabled duplicate exists so a parent scope may continue the lookup.
pub fn VariableList::one_normalized(
  self : VariableList,
  key : String,
) -> Variable? {
  let current = self.one(key)
  match current {
    Some(variable) if !variable.disabled() => return Some(variable)
    _ => ()
  }
  let entries = self.items.reference_values(key)
  let mut index = entries.length() - 1
  while index >= 0 {
    if !entries[index].disabled() {
      let selected = entries[index]
      self.items.pin_reference(key, selected)
      return Some(selected)
    }
    index -= 1
  }
  current
}

///|
pub fn VariableList::add(self : VariableList, variable : Variable) -> Unit {
  self.items.add(variable)
}

///|
pub fn VariableList::add_json(self : VariableList, definition : Json) -> Unit {
  self.items.add(Variable::new(Some(definition)))
}

///|
pub fn VariableList::remove(self : VariableList, key : String) -> Unit {
  self.items.remove_key(key)
}

///|
pub fn VariableList::remove_enabled(self : VariableList, key : String) -> Unit {
  self.items.remove_if(fn(variable) {
    variable.key_string() == Some(key) && !variable.disabled()
  })
}

///|
pub fn VariableList::clear(self : VariableList) -> Unit {
  self.items.clear()
}

///|
pub fn VariableList::to_json(self : VariableList) -> Json {
  self.items.to_json()
}

///|
pub fn VariableList::to_object(
  self : VariableList,
  exclude_disabled~ : Bool = false,
  case_sensitive~ : Bool = false,
) -> Map[String, Json] {
  let _ = case_sensitive
  let result : Map[String, Json] = Map([])
  for variable in self.items.all() {
    if exclude_disabled && variable.disabled() {
      continue
    }
    match variable.key_string() {
      Some(key) =>
        match variable.get() {
          Value(value) => result.set(key, value)
          Undefined => ()
        }
      None => ()
    }
  }
  result
}

///|
pub fn VariableList::replace(
  self : VariableList,
  text : String,
  overrides? : Array[&@property.VariableSource],
  dynamics? : @property.DynamicVariables,
  preserve_dynamic~ : Bool = false,
) -> String {
  let sources : Array[&@property.VariableSource] = [self]
  match overrides {
    Some(values) =>
      for value in values {
        sources.push(value)
      }
    None => ()
  }
  if preserve_dynamic {
    @property.replace_substitutions_without_dynamics(text, sources)
  } else {
    @property.replace_substitutions(text, sources, dynamics?)
  }
}

///|
/// Resolves with this list first, then each owner carrying variables.
pub fn VariableList::substitute(
  self : VariableList,
  value : Json,
  overrides? : Array[&@property.VariableSource],
  dynamics? : @property.DynamicVariables,
) -> Json {
  let sources : Array[&@property.VariableSource] = [self]
  let mut parent = @property.PropertyOwner::owner_raw_parent(self.items)
  while true {
    match parent {
      None => break
      Some(owner) => {
        match owner.owner_variables() {
          Some(source) => sources.push(source)
          None => ()
        }
        parent = owner.owner_raw_parent()
      }
    }
  }
  match overrides {
    Some(values) =>
      for value in values {
        if !contains_source(sources, value) {
          sources.push(value)
        }
      }
    None => ()
  }
  @property.replace_substitutions_in(value, sources, dynamics?)
}

///|
fn contains_source(
  sources : Array[&@property.VariableSource],
  candidate : &@property.VariableSource,
) -> Bool {
  for source in sources {
    if source.variable_uid() == candidate.variable_uid() {
      return true
    }
  }
  false
}

///|
#derive(Eq, Debug)
pub struct SyncOperations {
  created : Array[String]
  updated : Array[String]
  deleted : Array[String]
}

///|
pub fn VariableList::sync_from_object(
  self : VariableList,
  values : Map[String, Json],
  track~ : Bool = false,
  prune~ : Bool = true,
) -> SyncOperations? {
  let operations = if track {
    Some({ created: [], updated: [], deleted: [], })
  } else {
    None
  }
  values.each(fn(key, value) {
    match self.one(key) {
      Some(existing) => {
        existing.set(Value(value))
        match operations {
          Some(ops) => ops.updated.push(key)
          None => ()
        }
      }
      None => {
        self.add_json(
          Json::object({ "key": Json::string(key), "value": value }),
        )
        match operations {
          Some(ops) => ops.created.push(key)
          None => ()
        }
      }
    }
  })
  if prune {
    let keys : Array[String] = []
    for variable in self.items.all() {
      match variable.key_string() {
        Some(key) =>
          if !values.contains(key) && !keys.contains(key) {
            keys.push(key)
          }
        None => ()
      }
    }
    for key in keys {
      self.remove(key)
      match operations {
        Some(ops) => ops.deleted.push(key)
        None => ()
      }
    }
  }
  operations
}

///|
pub fn VariableList::sync_to_object(
  self : VariableList,
  target? : Map[String, Json],
) -> Map[String, Json] {
  let result = match target {
    Some(value) => value
    None => Map([])
  }
  let keys : Array[String] = []
  result.each(fn(key, _value) { keys.push(key) })
  for key in keys {
    if self.items.one(key) is None {
      result.remove(key)
    }
  }
  for variable in self.items.all() {
    match variable.key_string() {
      Some(key) =>
        match variable.get() {
          Value(value) => result.set(key, value)
          Undefined => ()
        }
      None => ()
    }
  }
  result
}

///|
pub impl @property.VariableSource for VariableList with fn variable_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.VariableSource for VariableList with fn variable_lookup(
  self,
  key,
) {
  match self.one_normalized(key) {
    Some(variable) =>
      if variable.disabled() {
        None
      } else {
        @property.VariableSource::variable_lookup(variable, key)
      }
    None => None
  }
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.items)
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_raw_parent(self) {
  @property.PropertyOwner::owner_raw_parent(self.items)
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.items, parent)
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_is_list(_self) {
  true
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_lookup(
  self,
  key,
) {
  @property.PropertyOwner::owner_lookup(self.items, key)
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_variables(self) {
  Some(self)
}

///|
pub impl @property.PropertyOwner for VariableList with fn owner_remove_member(
  self,
  target,
) {
  @property.PropertyOwner::owner_remove_member(self.items, target)
}
