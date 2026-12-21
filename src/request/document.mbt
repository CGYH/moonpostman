///|
/// A structural error in an external Collection document. The path identifies
/// the field that violates the supported v2.1 object-model contract.
pub suberror CollectionDocumentError {
  InvalidDocument(path~ : String, reason~ : String)
}

///|
fn document_error(path : String, reason : String) -> CollectionDocumentError {
  CollectionDocumentError::InvalidDocument(path~, reason~)
}

///|
fn document_object(
  value : Json,
  path : String,
) -> Map[String, Json] raise CollectionDocumentError {
  match value {
    Json::Object(fields) => fields
    _ => raise document_error(path, "expected an object")
  }
}

///|
fn document_name(
  fields : Map[String, Json],
  path : String,
) -> Unit raise CollectionDocumentError {
  match fields.get("name") {
    Some(Json::String(_)) => ()
    Some(_) => raise document_error(path + ".name", "expected a string")
    None => raise document_error(path + ".name", "required field is missing")
  }
}

///|
fn document_method(
  value : Json?,
  path : String,
) -> Unit raise CollectionDocumentError {
  match value {
    None | Some(Json::String(_)) => ()
    Some(_) => raise document_error(path, "expected a string")
  }
}

///|
fn document_entries(
  value : Json?,
  path : String,
) -> Unit raise CollectionDocumentError {
  match value {
    Some(Json::Array(entries)) =>
      for index, entry in entries {
        let fields = document_object(
          entry,
          path + "[" + index.to_string() + "]",
        )
        match fields.get("item") {
          Some(Json::Array(_)) =>
            document_entries(
              fields.get("item"),
              path + "[" + index.to_string() + "].item",
            )
          Some(_) =>
            raise document_error(
              path + "[" + index.to_string() + "].item",
              "expected an array",
            )
          None =>
            match fields.get("request") {
              Some(Json::String(_)) => ()
              Some(Json::Object(request)) =>
                document_method(
                  request.get("method"),
                  path + "[" + index.to_string() + "].request.method",
                )
              Some(_) =>
                raise document_error(
                  path + "[" + index.to_string() + "].request",
                  "expected a string or object",
                )
              None =>
                raise document_error(
                  path + "[" + index.to_string() + "].request",
                  "required field is missing",
                )
            }
        }
      }
    Some(_) => raise document_error(path, "expected an array")
    None => ()
  }
}

///|
/// Validates and constructs an external Collection document without silently
/// supplying required information or changing field types. Programmatic
/// `Collection::new` remains available for permissive model construction.
pub fn Collection::from_document_json(
  definition : Json,
) -> Collection raise CollectionDocumentError {
  let fields = document_object(definition, "$")
  let info = match fields.get("info") {
    Some(value) => document_object(value, "$.info")
    None => raise document_error("$.info", "required field is missing")
  }
  document_name(info, "$.info")
  document_entries(fields.get("item"), "$.item")
  Collection::new(definition)
}
