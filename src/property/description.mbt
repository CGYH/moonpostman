///|
/// Minimal description value carried by a property. The full Description type
/// and its own test suite belong to a later stage; this internal form only
/// implements what `Property` needs: initialisation, update and serialisation.
struct Description {
  mut content_value : String?
  mut mime_type : String?
}

///|
fn Description::empty() -> Description {
  { content_value: None, mime_type: None, }
}

///|
fn Description::new(definition : Json?) -> Description {
  let description = Description::empty()
  match definition {
    Some(Json::String(text)) => {
      description.content_value = Some(text)
      description.mime_type = Some("text/plain")
    }
    Some(Json::Object(members)) => {
      match members.get("content") {
        Some(Json::String(text)) => description.content_value = Some(text)
        _ => ()
      }
      match members.get("type") {
        Some(Json::String(text)) => description.mime_type = Some(text)
        _ => ()
      }
    }
    _ => ()
  }
  description
}

///|
fn Description::update(
  self : Description,
  content : String,
  type_? : String,
) -> Unit {
  self.content_value = Some(content)
  self.mime_type = Some(
    match type_ {
      Some(value) => value
      None => "text/plain"
    },
  )
}

///|
fn Description::to_json(self : Description) -> Json {
  let members : Map[String, Json] = Map([])
  match self.content_value {
    Some(text) => members.set("content", Json::string(text))
    None => ()
  }
  match self.mime_type {
    Some(text) => members.set("type", Json::string(text))
    None => ()
  }
  Json::object(members)
}
