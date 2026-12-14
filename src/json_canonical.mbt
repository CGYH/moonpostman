///|
/// Encodes a JSON value as text with object members in ascending key order.
///
/// This is the deterministic counterpart of `Json::stringify`: it emits no
/// whitespace, and object members are ordered by `String` comparison instead of
/// insertion order, so two structurally equal values always encode to the same
/// text. Scalars are delegated to `Json::stringify`, which keeps string escaping
/// and number formatting identical to the core library.
pub fn canonical_json(value : Json) -> String {
  let builder = StringBuilder(capacity=16)
  write_canonical_json(value, builder)
  builder.to_string()
}

///|
/// Writes `value` to `builder` following the ordering rules of
/// `canonical_json`.
fn write_canonical_json(value : Json, builder : StringBuilder) -> Unit {
  match value {
    Json::Object(members) => {
      let entries = members.to_array()
      entries.sort_by(fn(left, right) { left.0[:].lexical_compare(right.0[:]) })
      builder.write_char('{')
      for index, entry in entries {
        if index > 0 {
          builder.write_char(',')
        }
        builder.write_string(Json::string(entry.0).stringify())
        builder.write_char(':')
        write_canonical_json(entry.1, builder)
      }
      builder.write_char('}')
    }
    Json::Array(items) => {
      builder.write_char('[')
      for index, item in items {
        if index > 0 {
          builder.write_char(',')
        }
        write_canonical_json(item, builder)
      }
      builder.write_char(']')
    }
    scalar => builder.write_string(scalar.stringify())
  }
}
