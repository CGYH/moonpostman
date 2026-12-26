///|
/// Minimal description value carried by a property. The full Description type
/// and its own test suite belong to a later stage; this internal form only
/// implements what `Property` needs: initialisation, update and serialisation.
struct Description {
  mut content_value : Json?
  mut mime_type : String?
  extra : Map[String, Json]
}

///|
fn Description::empty() -> Description {
  { content_value: None, mime_type: None, extra: Map([]), }
}

///|
fn Description::new(definition : Json?) -> Description {
  let description = Description::empty()
  match definition {
    Some(Json::String(text)) => {
      description.content_value = Some(Json::string(text))
      description.mime_type = Some("text/plain")
    }
    Some(Json::Object(members)) => {
      members.each(fn(key, value) {
        if key != "content" && key != "type" {
          description.extra.set(key, value)
        }
      })
      description.content_value = members.get("content")
      description.mime_type = Some(
        match members.get("type") {
          Some(Json::String(text)) if text.length() > 0 => text
          _ => "text/plain"
        },
      )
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
  self.update_json(Json::string(content), type_?)
}

///|
fn Description::update_json(
  self : Description,
  definition : Json,
  type_? : String,
) -> Unit {
  match definition {
    Json::Object(members) => {
      members.each(fn(key, value) {
        if key != "content" && key != "type" {
          self.extra.set(key, value)
        }
      })
      self.content_value = members.get("content")
      self.mime_type = Some(
        match members.get("type") {
          Some(Json::String(text)) if text.length() > 0 => text
          _ => type_.unwrap_or("text/plain")
        },
      )
    }
    _ => {
      self.content_value = Some(definition)
      self.mime_type = Some(type_.unwrap_or("text/plain"))
    }
  }
}

///|
fn Description::to_json(self : Description) -> Json {
  let members : Map[String, Json] = Map([])
  self.extra.each(fn(key, value) { members.set(key, value) })
  match self.content_value {
    Some(text) => members.set("content", text)
    None => ()
  }
  match self.mime_type {
    Some(text) => members.set("type", Json::string(text))
    None => ()
  }
  Json::object(members)
}
