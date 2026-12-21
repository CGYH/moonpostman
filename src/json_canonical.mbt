///|
/// Encodes a JSON value as text with object members in ascending key order.
///
/// This is the deterministic counterpart of `Json::stringify`: it emits no
/// whitespace, and object members are ordered by `String` comparison instead of
/// insertion order, so two structurally equal values always encode to the same
/// text. Scalars are delegated to `Json::stringify`, which keeps string escaping
/// and number formatting identical to the core library.
pub fn canonical_json(value : Json) -> String {
  canonical_json_ordered(value, [])
}

///|
/// Encodes an object with declared fields first, then unknown fields in key
/// order. Nested objects use key order unless they have their own declaration.
pub fn canonical_json_ordered(
  value : Json,
  known_fields : Array[String],
) -> String {
  let builder = StringBuilder(capacity=16)
  write_canonical_json_ordered(value, known_fields, builder)
  builder.to_string()
}

///|
/// Parses JSON with explicit errors for invalid documents. Object duplicate
/// keys follow the core parser's last-value-wins behavior.
pub fn parse_json(text : String) -> Json raise @json.ParseError {
  @json.parse(text)
}

///|
/// Serializes a collection with v2.1's public field order and deterministic
/// ordering for all nested extension objects.
pub fn collection_to_canonical_json(collection : @request.Collection) -> String {
  canonical_json_ordered(collection.to_document_json(), [
    "info", "item", "event", "auth", "variable",
  ])
}

///|
fn write_canonical_json_ordered(
  value : Json,
  known_fields : Array[String],
  builder : StringBuilder,
) -> Unit {
  match value {
    Json::Object(members) => {
      let entries : Array[(String, Json)] = []
      for key in known_fields {
        match members.get(key) {
          Some(item) => entries.push((key, item))
          None => ()
        }
      }
      let remaining = members
        .to_array()
        .filter(fn(entry) { !known_fields.contains(entry.0) })
      remaining.sort_by(fn(left, right) {
        left.0[:].lexical_compare(right.0[:])
      })
      for entry in remaining {
        entries.push(entry)
      }
      builder.write_char('{')
      for index, entry in entries {
        if index > 0 {
          builder.write_char(',')
        }
        builder.write_string(Json::string(entry.0).stringify())
        builder.write_char(':')
        write_canonical_json_ordered(entry.1, [], builder)
      }
      builder.write_char('}')
    }
    Json::Array(items) => {
      builder.write_char('[')
      for index, item in items {
        if index > 0 {
          builder.write_char(',')
        }
        write_canonical_json_ordered(item, [], builder)
      }
      builder.write_char(']')
    }
    scalar => builder.write_string(scalar.stringify())
  }
}
