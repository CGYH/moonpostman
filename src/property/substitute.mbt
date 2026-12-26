///|
/// One variable definition available during substitution. `disabled` entries
/// never satisfy a lookup, matching the reference behaviour where a disabled
/// duplicate is skipped in favour of an older enabled one or a later source.
pub struct VariableEntry {
  key : String
  value : Json
  disabled : Bool
}

///|
pub fn VariableEntry::new(
  key : String,
  value : Json,
  disabled~ : Bool = false,
) -> VariableEntry {
  { key, value, disabled, }
}

///|
/// A source of variable values. The reference SDK accepts variable lists and
/// plain objects; the typed API accepts anything implementing this trait.
pub(open) trait VariableSource {
  fn variable_uid(Self) -> Int32
  fn variable_lookup(Self, String) -> Json?
}

///|
/// An ordered snapshot of variable definitions. Duplicate keys follow the
/// reference lookup: the last enabled definition wins.
pub struct VariableSnapshot {
  uid : Int32
  entries : Array[VariableEntry]
}

///|
pub fn VariableSnapshot::new(
  entries : Array[VariableEntry],
) -> VariableSnapshot {
  { uid: next_uid(), entries, }
}

///|
pub fn VariableSnapshot::empty() -> VariableSnapshot {
  { uid: next_uid(), entries: [], }
}

///|
pub fn VariableSnapshot::from_pairs(
  pairs : Array[(String, Json)],
) -> VariableSnapshot {
  let entries : Array[VariableEntry] = []
  for pair in pairs {
    entries.push(VariableEntry::new(pair.0, pair.1))
  }
  { uid: next_uid(), entries, }
}

///|
/// Builds a snapshot from a JSON object, keeping insertion order.
pub fn VariableSnapshot::from_json(value : Json) -> VariableSnapshot {
  let entries : Array[VariableEntry] = []
  match value {
    Json::Object(members) =>
      members.each(fn(key, item) { entries.push(VariableEntry::new(key, item)) })
    _ => ()
  }
  { uid: next_uid(), entries, }
}

///|
pub impl VariableSource for VariableSnapshot with fn variable_uid(self) {
  self.uid
}

///|
pub impl VariableSource for VariableSnapshot with fn variable_lookup(self, key) {
  let mut index = self.entries.length() - 1
  while index >= 0 {
    let entry = self.entries[index]
    if entry.key == key && !entry.disabled {
      match entry.value {
        Json::Null => return None
        value => return Some(value)
      }
    }
    index -= 1
  }
  None
}

///|
/// The number of replacement passes the reference implementation allows.
pub let subreplace_limit : Int32 = 19

///|
/// Replaces `{{name}}` tokens using the sources from left to right. Every pass
/// replaces all resolvable tokens; the loop stops after 19 passes, matching the
/// reference substitutor.
pub fn replace_substitutions(
  text : String,
  sources : Array[&VariableSource],
  dynamics? : DynamicVariables,
) -> String {
  let all : Array[&VariableSource] = []
  for source in sources {
    all.push(source)
  }
  match dynamics {
    Some(value) => all.push(value)
    None => all.push(DynamicVariables::host())
  }
  replace_substitutions_with_sources(text, all)
}

///|
/// Resolve only explicitly supplied sources; built-in dynamic generators are
/// not consulted. This supports callers preparing literal templates offline.
pub fn replace_substitutions_without_dynamics(
  text : String,
  sources : Array[&VariableSource],
) -> String {
  replace_substitutions_with_sources(text, sources)
}

///|
fn replace_substitutions_with_sources(
  text : String,
  sources : Array[&VariableSource],
) -> String {
  let mut current = text
  let mut substitutions = 0
  while true {
    let (next, replacements) = replace_once(current, sources)
    current = next
    if replacements > 0 {
      substitutions += 1
    }
    if replacements == 0 || substitutions >= subreplace_limit {
      break
    }
  }
  current
}

///|
/// Recursively substitutes strings inside a JSON value, returning a new value.
pub fn replace_substitutions_in(
  value : Json,
  sources : Array[&VariableSource],
  dynamics? : DynamicVariables,
) -> Json {
  let all : Array[&VariableSource] = []
  for source in sources {
    all.push(source)
  }
  match dynamics {
    Some(value) => all.push(value)
    None => all.push(DynamicVariables::host())
  }
  replace_substitutions_in_with_sources(value, all)
}

///|
fn replace_substitutions_in_with_sources(
  value : Json,
  sources : Array[&VariableSource],
) -> Json {
  match value {
    Json::Object(members) => {
      let result : Map[String, Json] = Map([])
      members.each(fn(key, item) {
        result.set(key, replace_value_with_sources(item, sources))
      })
      Json::object(result)
    }
    Json::Array(items) => {
      // The reference static helper merges a root array into a fresh object:
      // keys become "0", "1", ... while nested arrays inside objects/arrays
      // keep their array shape. VariableScope wraps string/array roots before
      // calling this helper, so scope.replaceIn preserves the wrapper value.
      let result : Map[String, Json] = Map([])
      for index, item in items {
        result.set(index.to_string(), replace_value_with_sources(item, sources))
      }
      Json::object(result)
    }
    Json::String(_) => value
    scalar => scalar
  }
}

///|
fn replace_value_with_sources(
  value : Json,
  sources : Array[&VariableSource],
) -> Json {
  match value {
    Json::String(text) =>
      Json::string(replace_substitutions_with_sources(text, sources))
    Json::Array(items) => {
      let result : Array[Json] = []
      for item in items {
        result.push(replace_value_with_sources(item, sources))
      }
      Json::array(result)
    }
    Json::Object(members) => {
      let result : Map[String, Json] = Map([])
      members.each(fn(key, item) {
        result.set(key, replace_value_with_sources(item, sources))
      })
      Json::object(result)
    }
    scalar => scalar
  }
}

///|
/// Collects every distinct `{{name}}` token in a JSON value, in first-encounter
/// order. Traversal covers objects and arrays recursively and remembers visited
/// containers so shared or cyclic structures cannot recurse forever.
pub fn find_substitutions(value : Json) -> Array[String] {
  let result : Array[String] = []
  let seen_arrays : Array[Array[Json]] = []
  let seen_objects : Array[Map[String, Json]] = []
  collect_substitutions(value, seen_arrays, seen_objects, result)
  result
}

///|
fn collect_substitutions(
  value : Json,
  seen_arrays : Array[Array[Json]],
  seen_objects : Array[Map[String, Json]],
  result : Array[String],
) -> Unit {
  match value {
    Json::Array(items) => {
      if array_contains_identity(seen_arrays, items) {
        return
      }
      seen_arrays.push(items)
      for item in items {
        collect_substitutions(item, seen_arrays, seen_objects, result)
      }
    }
    Json::Object(members) => {
      if map_contains_identity(seen_objects, members) {
        return
      }
      seen_objects.push(members)
      members.each(fn(_key, item) {
        collect_substitutions(item, seen_arrays, seen_objects, result)
      })
    }
    Json::String(text) => collect_tokens(text, result)
    _ => ()
  }
}

///|
fn array_contains_identity(
  seen : Array[Array[Json]],
  candidate : Array[Json],
) -> Bool {
  for entry in seen {
    if physical_equal(entry, candidate) {
      return true
    }
  }
  false
}

///|
fn map_contains_identity(
  seen : Array[Map[String, Json]],
  candidate : Map[String, Json],
) -> Bool {
  for entry in seen {
    if physical_equal(entry, candidate) {
      return true
    }
  }
  false
}

///|
fn add_token(result : Array[String], token : String) -> Unit {
  for existing in result {
    if existing == token {
      return
    }
  }
  result.push(token)
}

///|
fn collect_tokens(text : String, result : Array[String]) -> Unit {
  let mut index = 0
  while index < text.length() {
    match match_variable_token(text, index) {
      Some((token, end)) => {
        add_token(result, token)
        index = end
      }
      None => index += 1
    }
  }
}

///|
fn replace_once(
  text : String,
  sources : Array[&VariableSource],
) -> (String, Int32) {
  let builder = StringBuilder(capacity=text.length())
  let mut replacements = 0
  let mut index = 0
  while index < text.length() {
    match match_variable_token(text, index) {
      Some((token, end)) => {
        replacements += 1
        match resolve_token(token, sources) {
          Some(replacement) => builder.write_string(replacement)
          None => builder.write_string(text[index:end].to_owned())
        }
        index = end
      }
      None => {
        match text.get_char(index) {
          Some(character) => builder.write_char(character)
          None => ()
        }
        index += 1
      }
    }
  }
  (builder.to_string(), replacements)
}

///|
/// Matches the reference pattern `{{([^{}]*?)}}` at `start`, returning the token
/// text and the index just after the closing braces.
fn match_variable_token(text : String, start : Int32) -> (String, Int32)? {
  if start + 1 >= text.length() {
    return None
  }
  match (text.get(start), text.get(start + 1)) {
    (Some(left), Some(right)) =>
      if left != 0x7B || right != 0x7B {
        return None
      }
    _ => return None
  }
  let mut index = start + 2
  while index < text.length() {
    match text.get(index) {
      Some(unit) =>
        if unit == 0x7B || unit == 0x7D {
          break
        } else {
          index += 1
        }
      None => break
    }
  }
  if index + 1 < text.length() {
    let first = text.get(index)
    let second = text.get(index + 1)
    match (first, second) {
      (Some(close1), Some(close2)) =>
        if close1 == 0x7D && close2 == 0x7D {
          return Some((text[start + 2:index].to_owned(), index + 2))
        }
      _ => ()
    }
  }
  None
}

///|
fn resolve_token(token : String, sources : Array[&VariableSource]) -> String? {
  for source in sources {
    match source.variable_lookup(token) {
      Some(value) => return json_replacement_text(value)
      None => ()
    }
  }
  None
}

///|
/// Converts a found value the way the reference substitutor does: strings,
/// numbers and booleans become text; anything else leaves the token in place.
fn json_replacement_text(value : Json) -> String? {
  match value {
    Json::String(text) => Some(text)
    Json::Number(number, ..) => Some(Json::number(number).stringify())
    Json::True => Some("true")
    Json::False => Some("false")
    Json::Null => Some("null")
    Json::Object(_) => Some("[object Object]")
    Json::Array(items) => Some(json_array_text(items))
  }
}

///|
fn json_array_text(items : Array[Json]) -> String {
  let builder = StringBuilder(capacity=32)
  for index, item in items {
    if index > 0 {
      builder.write_char(',')
    }
    match item {
      Json::String(text) => builder.write_string(text)
      Json::Number(number, ..) =>
        builder.write_string(Json::number(number).stringify())
      Json::True => builder.write_string("true")
      Json::False => builder.write_string("false")
      Json::Null => ()
      Json::Object(_) => builder.write_string("[object Object]")
      Json::Array(values) => builder.write_string(json_array_text(values))
    }
  }
  builder.to_string()
}
