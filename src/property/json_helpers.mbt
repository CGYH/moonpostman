///|
/// Helpers shared by the property types. The reference implementation is
/// JavaScript, so a few conversions below spell out the exact truthiness and
/// stringification rules instead of guessing them at each call site.

///|
/// Returns the JavaScript truthiness of a JSON value. `false`, `null`, `0`,
/// `NaN` and the empty string are falsy; every array and object is truthy.
pub fn json_truthy(value : Json) -> Bool {
  match value {
    Json::Null => false
    Json::False => false
    Json::True => true
    Json::Number(number, ..) => number != 0.0 && number == number
    Json::String(text) => text.length() > 0
    Json::Array(_) | Json::Object(_) => true
  }
}

///|
/// Converts a JSON scalar to the string JavaScript would produce in a property
/// lookup. Objects, arrays and null have no scalar form.
pub fn json_string_value(value : Json) -> String? {
  match value {
    Json::String(text) => Some(text)
    Json::Number(number, ..) => Some(Json::number(number).stringify())
    Json::True => Some("true")
    Json::False => Some("false")
    Json::Null => None
    Json::Array(_) | Json::Object(_) => None
  }
}

///|
/// Deep-copies a JSON value so callers cannot mutate stored metadata or fields
/// through a returned map.
pub fn clone_json(value : Json) -> Json {
  match value {
    Json::Object(members) => {
      let copy : Map[String, Json] = Map([])
      members.each(fn(key, item) { copy.set(key, clone_json(item)) })
      Json::object(copy)
    }
    Json::Array(items) => {
      let copy : Array[Json] = []
      for item in items {
        copy.push(clone_json(item))
      }
      Json::array(copy)
    }
    scalar => scalar
  }
}

///|
/// Reads `key` from a JSON object, if the value is an object.
pub fn json_object_get(value : Json, key : String) -> Json? {
  match value {
    Json::Object(members) => members.get(key)
    _ => None
  }
}

///|
/// Returns whether `key` is an own member of a JSON object.
pub fn json_object_has(value : Json, key : String) -> Bool {
  match value {
    Json::Object(members) => members.contains(key)
    _ => false
  }
}
