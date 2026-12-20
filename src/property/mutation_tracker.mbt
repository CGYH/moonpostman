///|
/// The key of a mutation: a single field name or a nested path.
pub enum MutationKey {
  Name(String)
  Path(Array[String])
}

///|
/// One recorded change. A missing value means `unset`; a present value means
/// `set`; the optional metadata is the third array element of the reference
/// format.
pub struct Mutation {
  key : MutationKey
  value : Json?
  metadata : Json?
}

///|
pub fn Mutation::set(key : String, value : Json) -> Mutation {
  { key: MutationKey::Name(key), value: Some(value), metadata: None, }
}

///|
pub fn Mutation::set_path(path : Array[String], value : Json) -> Mutation {
  { key: MutationKey::Path(path), value: Some(value), metadata: None, }
}

///|
pub fn Mutation::set_with_metadata(
  key : String,
  value : Json,
  metadata : Json,
) -> Mutation {
  { key: MutationKey::Name(key), value: Some(value), metadata: Some(metadata), }
}

///|
pub fn Mutation::unset(key : String) -> Mutation {
  { key: MutationKey::Name(key), value: None, metadata: None, }
}

///|
pub fn Mutation::unset_path(path : Array[String]) -> Mutation {
  { key: MutationKey::Path(path), value: None, metadata: None, }
}

///|
/// Serialises one mutation back to the reference array format.
pub fn Mutation::to_json(self : Mutation) -> Json {
  let items : Array[Json] = []
  match self.key {
    MutationKey::Name(name) => items.push(Json::string(name))
    MutationKey::Path(path) => {
      let parts : Array[Json] = []
      for part in path {
        parts.push(Json::string(part))
      }
      items.push(Json::array(parts))
    }
  }
  match self.value {
    Some(value) => items.push(value)
    None => ()
  }
  match self.metadata {
    Some(metadata) => items.push(metadata)
    None => ()
  }
  Json::array(items)
}

///|
/// Parses a primitive mutation. Empty arrays, arrays longer than three, and
/// keys that are neither strings nor string arrays are rejected.
pub fn Mutation::from_json(value : Json) -> Mutation? {
  match value {
    Json::Array(items) => {
      let length = items.length()
      if length == 0 || length > 3 {
        return None
      }
      let key = match mutation_key_from_json(items[0]) {
        Some(key) => key
        None => return None
      }
      let mutation_value = if length >= 2 { Some(items[1]) } else { None }
      let metadata = if length == 3 { Some(items[2]) } else { None }
      Some({ key, value: mutation_value, metadata, })
    }
    _ => None
  }
}

///|
fn mutation_key_from_json(value : Json) -> MutationKey? {
  match value {
    Json::String(text) => Some(MutationKey::Name(text))
    Json::Array(items) => {
      let path : Array[String] = []
      for item in items {
        match item {
          Json::String(part) => path.push(part)
          _ => return None
        }
      }
      Some(MutationKey::Path(path))
    }
    _ => None
  }
}

///|
/// The compacted storage key: paths are joined with dots.
pub fn Mutation::key_string(self : Mutation) -> String {
  match self.key {
    MutationKey::Name(name) => name
    MutationKey::Path(path) => {
      let builder = StringBuilder(capacity=16)
      for index, part in path {
        if index > 0 {
          builder.write_char('.')
        }
        builder.write_string(part)
      }
      builder.to_string()
    }
  }
}

///|
/// A target that can replay mutations. The instruction is `set` or `unset`,
/// derived from whether the mutation carries a value.
pub(open) trait MutationTarget {
  fn apply_mutation(Self, String, Mutation) -> Unit
}

///|
/// Records and replays changes. New mutations go to `stream`; `compact` moves
/// them into `compacted`, where the last mutation for a key path wins.
pub struct MutationTracker {
  base : PropertyBase
  mut auto_compact_value : Bool
  stream : Array[Mutation]
  compacted : Map[String, Mutation]
}

///|
pub fn MutationTracker::new(definition : Json?) -> MutationTracker {
  let tracker = {
    base: PropertyBase::new(definition),
    auto_compact_value: false,
    stream: [],
    compacted: Map([]),
  }
  match definition {
    Some(root) =>
      tracker.base.retain_extensions(root, [
        "autoCompact", "stream", "compacted",
      ])
    None => ()
  }
  match definition {
    Some(Json::Object(members)) => {
      match members.get("autoCompact") {
        Some(value) => tracker.auto_compact_value = json_truthy(value)
        None => ()
      }
      match members.get("stream") {
        Some(Json::Array(items)) =>
          for item in items {
            match Mutation::from_json(item) {
              Some(mutation) => tracker.stream.push(mutation)
              None => ()
            }
          }
        _ => ()
      }
      match members.get("compacted") {
        Some(Json::Object(entries)) =>
          entries.each(fn(key, value) {
            match Mutation::from_json(value) {
              Some(mutation) => tracker.compacted.set(key, mutation)
              None => ()
            }
          })
        _ => ()
      }
    }
    _ => ()
  }
  tracker
}

///|
pub fn MutationTracker::auto_compact(self : MutationTracker) -> Bool {
  self.auto_compact_value
}

///|
pub fn MutationTracker::stream(self : MutationTracker) -> Array[Mutation] {
  self.stream.copy()
}

///|
pub fn MutationTracker::compacted(
  self : MutationTracker,
) -> Map[String, Mutation] {
  let copy : Map[String, Mutation] = Map([])
  self.compacted.each(fn(key, value) { copy.set(key, value) })
  copy
}

///|
/// Records a mutation, or compacts it immediately when auto-compaction is on.
pub fn MutationTracker::add_mutation(
  self : MutationTracker,
  mutation : Mutation,
) -> Unit {
  if self.auto_compact_value {
    self.add_and_compact(mutation)
  } else {
    self.stream.push(mutation)
  }
}

///|
/// Parses and records a mutation; invalid values are ignored.
pub fn MutationTracker::add_json(
  self : MutationTracker,
  mutation : Json,
) -> Unit {
  match Mutation::from_json(mutation) {
    Some(parsed) => self.add_mutation(parsed)
    None => ()
  }
}

///|
/// Stores a mutation in the compacted map, replacing an earlier one with the
/// same key path.
pub fn MutationTracker::add_and_compact(
  self : MutationTracker,
  mutation : Mutation,
) -> Unit {
  self.compacted.set(mutation.key_string(), mutation)
}

///|
/// Records `set` or `unset` with its payload. Unknown instructions, empty
/// payloads and payloads longer than three elements are ignored.
pub fn MutationTracker::track(
  self : MutationTracker,
  instruction : String,
  payload : Array[Json],
) -> Unit {
  if instruction != "set" && instruction != "unset" {
    return
  }
  let length = payload.length()
  if length == 0 || length > 3 {
    return
  }
  let key = match mutation_key_from_json(payload[0]) {
    Some(key) => key
    None => return
  }
  let value = if length >= 2 { Some(payload[1]) } else { None }
  let metadata = if length == 3 { Some(payload[2]) } else { None }
  self.add_mutation({ key, value, metadata, })
}

///|
/// Moves every stream mutation into the compacted map and empties the stream.
pub fn MutationTracker::compact(self : MutationTracker) -> Unit {
  for mutation in self.stream {
    self.add_and_compact(mutation)
  }
  self.stream.clear()
}

///|
pub fn MutationTracker::count(self : MutationTracker) -> Int32 {
  self.stream.length().to_int() + self.compacted.length().to_int()
}

///|
fn apply_one_mutation(target : &MutationTarget, mutation : Mutation) -> Unit {
  let instruction = match mutation.value {
    Some(_) => "set"
    None => "unset"
  }
  target.apply_mutation(instruction, mutation)
}

///|
/// Replays compacted mutations first, then the stream, preserving FIFO order
/// across the two stores.
pub fn MutationTracker::apply_on(
  self : MutationTracker,
  target? : &MutationTarget,
) -> Unit {
  match target {
    None => ()
    Some(target) => {
      self.compacted.each(fn(_key, mutation) {
        apply_one_mutation(target, mutation)
      })
      for mutation in self.stream {
        apply_one_mutation(target, mutation)
      }
    }
  }
}

///|
/// Serialises the tracker, including `autoCompact`, `stream`, `compacted` and
/// non-empty metadata.
pub fn MutationTracker::to_json(self : MutationTracker) -> Json {
  let members : Map[String, Json] = Map([])
  match self.base.to_json() {
    Json::Object(values) =>
      values.each(fn(key, value) { members.set(key, value) })
    _ => ()
  }
  if self.base.meta_map.length() > 0 {
    let meta : Map[String, Json] = Map([])
    self.base.meta_map.each(fn(key, value) { meta.set(key, clone_json(value)) })
    members.set("_", Json::object(meta))
  }
  members.set("autoCompact", Json::boolean(self.auto_compact_value))
  let stream_items : Array[Json] = []
  for mutation in self.stream {
    stream_items.push(mutation.to_json())
  }
  members.set("stream", Json::array(stream_items))
  let compacted_items : Map[String, Json] = Map([])
  self.compacted.each(fn(key, mutation) {
    compacted_items.set(key, mutation.to_json())
  })
  members.set("compacted", Json::object(compacted_items))
  Json::object(members)
}

///|
pub fn MutationTracker::is_mutation_tracker(_self : MutationTracker) -> Bool {
  true
}
