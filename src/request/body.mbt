///|
pub struct RequestBody {
  base : @property.PropertyBase
  mut mode_value : String?
  mut raw_value : Json?
  mut raw_null : Bool
  mut document_raw_value : Json?
  mut graphql_provided : Bool
  priv mut legacy_urlencoded_absent : Bool
  mut urlencoded_value : @property.PropertyList[QueryParam]?
  mut formdata_value : @property.PropertyList[FormParam]?
  mut file_value : Json?
  mut graphql_value : Json?
  mut options_value : Json?
  mut disabled_value : Json?
}

///|
pub fn RequestBody::new(definition : Json) -> RequestBody {
  let body = {
    base: @property.PropertyBase::new(Some(definition)),
    mode_value: None,
    raw_value: None,
    raw_null: false,
    document_raw_value: None,
    graphql_provided: false,
    legacy_urlencoded_absent: false,
    urlencoded_value: None,
    formdata_value: None,
    file_value: None,
    graphql_value: None,
    options_value: None,
    disabled_value: None,
  }
  body.base.retain_extensions(definition, [
    "mode", "raw", "urlencoded", "formdata", "file", "graphql", "options", "disabled",
  ])
  match definition {
    Json::Object(members) =>
      match members.get("mode") {
        Some(value) if @property.json_truthy(value) => ()
        _ => body.document_raw_value = members.get("raw")
      }
    _ => ()
  }
  match definition {
    Json::String(text) =>
      body.update(
        Json::object({ "mode": Json::string("raw"), "raw": Json::string(text) }),
      )
    _ => body.update(definition)
  }
  match body.urlencoded_value {
    Some(list) => list.set_parent(body)
    None => ()
  }
  match body.formdata_value {
    Some(list) => list.set_parent(body)
    None => ()
  }
  body
}

///|
pub fn RequestBody::from_text(text : String) -> RequestBody {
  RequestBody::new(
    Json::object({ "mode": Json::string("raw"), "raw": Json::string(text) }),
  )
}

///|
pub fn RequestBody::update(self : RequestBody, definition : Json) -> Unit {
  match definition {
    Json::String(text) =>
      self.update(
        Json::object({ "mode": Json::string("raw"), "raw": Json::string(text) }),
      )
    Json::Object(members) => {
      let mode = match members.get("mode") {
        Some(Json::String(name)) if name.length() > 0 =>
          match name.to_lower() {
            "file" | "formdata" | "graphql" | "raw" | "urlencoded" =>
              name.to_lower()
            _ => "raw"
          }
        Some(value) if @property.json_truthy(value) => "raw"
        _ => return
      }
      self.document_raw_value = None
      self.mode_value = Some(mode)
      self.raw_null = members.get("raw") == Some(Json::null())
      self.raw_value = match members.get("raw") {
        Some(value) =>
          if mode == "raw" && !@property.json_truthy(value) {
            Some(Json::string(""))
          } else {
            Some(value)
          }
        None => if mode == "raw" { Some(Json::string("")) } else { None }
      }
      self.legacy_urlencoded_absent = match members.get("urlencoded") {
        Some(Json::String(text)) => text.length() == 0
        None | Some(Json::Null) | Some(Json::Array(_)) => false
        Some(value) => !@property.json_truthy(value)
      }
      match members.get("urlencoded") {
        Some(Json::String(text)) =>
          self.urlencoded_value = if text.length() > 0 {
            Some(query_list(QueryParam::parse(text)))
          } else if mode == "urlencoded" {
            Some(query_list([]))
          } else {
            None
          }
        Some(Json::Array(items)) =>
          self.urlencoded_value = Some(query_list(items))
        Some(Json::Null) | None =>
          if mode == "urlencoded" {
            self.urlencoded_value = Some(query_list([]))
          } else {
            self.urlencoded_value = None
          }
        Some(value) =>
          if @property.json_truthy(value) {
            self.urlencoded_value = Some(query_list([value]))
          } else if mode == "urlencoded" {
            self.urlencoded_value = Some(query_list([]))
          } else {
            self.urlencoded_value = None
          }
      }
      match members.get("formdata") {
        Some(Json::Array(items)) => self.formdata_value = Some(form_list(items))
        Some(Json::Null) | None =>
          if mode == "formdata" {
            self.formdata_value = Some(form_list([]))
          } else {
            self.formdata_value = None
          }
        Some(value) =>
          if @property.json_truthy(value) {
            self.formdata_value = Some(form_list([value]))
          } else if mode == "formdata" {
            self.formdata_value = Some(form_list([]))
          } else {
            self.formdata_value = None
          }
      }
      match members.get("graphql") {
        Some(Json::Object(graphql)) => {
          let selected : Map[String, Json] = Map([])
          graphql.each(fn(key, value) { selected.set(key, value) })
          self.graphql_value = Some(Json::object(selected))
          self.graphql_provided = true
        }
        Some(value) =>
          if @property.json_truthy(value) {
            self.graphql_value = Some(value)
            self.graphql_provided = true
          } else if mode == "graphql" {
            self.graphql_value = Some(Json::object({}))
            self.graphql_provided = false
          } else {
            self.graphql_value = None
            self.graphql_provided = false
          }
        None => {
          if mode == "graphql" {
            self.graphql_value = Some(Json::object({}))
          } else {
            self.graphql_value = None
          }
          self.graphql_provided = false
        }
      }
      self.file_value = match members.get("file") {
        Some(Json::String(src)) =>
          Some(Json::object({ "src": Json::string(src) }))
        Some(value) => Some(value)
        None => None
      }
      self.options_value = match members.get("options") {
        Some(Json::Object(_)) => members.get("options")
        _ => None
      }
      self.disabled_value = members.get("disabled")
    }
    _ => ()
  }
  match self.urlencoded_value {
    Some(list) => list.set_parent(self)
    None => ()
  }
  match self.formdata_value {
    Some(list) => list.set_parent(self)
    None => ()
  }
}

///|
fn query_list(definitions : Array[Json]) -> @property.PropertyList[QueryParam] {
  let entries : Array[QueryParam] = []
  for definition in definitions {
    entries.push(QueryParam::new(definition))
  }
  @property.PropertyList::new(
    options=@property.ListOptions::new(
      index_key="key",
      allows_multiple_values=true,
    ),
    populate=entries,
  )
}

///|
fn form_list(definitions : Array[Json]) -> @property.PropertyList[FormParam] {
  let entries : Array[FormParam] = []
  for definition in definitions {
    entries.push(FormParam::new(definition))
  }
  @property.PropertyList::new(
    options=@property.ListOptions::new(
      index_key="key",
      allows_multiple_values=true,
    ),
    populate=entries,
  )
}

///|
pub fn RequestBody::set_parent(
  self : RequestBody,
  parent : &@property.PropertyOwner,
) -> Unit {
  @property.PropertyOwner::owner_set_parent(self, Some(parent))
}

///|
pub fn RequestBody::meta(
  self : RequestBody,
  keys? : Array[String],
) -> Map[String, Json] {
  self.base.meta(keys?)
}

///|
pub fn RequestBody::parent(self : RequestBody) -> &@property.PropertyOwner? {
  self.base.parent()
}

///|
pub fn RequestBody::for_each_parent(
  self : RequestBody,
  iterator : (&@property.PropertyOwner) -> Unit,
  with_root~ : Bool = false,
) -> Unit {
  self.base.for_each_parent(iterator, with_root~)
}

///|
pub fn RequestBody::find_in_parents(self : RequestBody, key : String) -> Json? {
  self.base.find_in_parents(key)
}

///|
pub fn RequestBody::find_parent_containing(
  self : RequestBody,
  predicate : (&@property.PropertyOwner) -> Bool,
) -> &@property.PropertyOwner? {
  self.base.find_parent_containing(predicate)
}

///|
pub fn RequestBody::mode(self : RequestBody) -> String? {
  self.mode_value
}

///|
pub fn RequestBody::set_mode(self : RequestBody, mode : String) -> Unit {
  self.mode_value = Some(mode)
}

///|
pub fn RequestBody::raw(self : RequestBody) -> Json? {
  self.raw_value
}

///|
pub fn RequestBody::urlencoded(
  self : RequestBody,
  legacy_empty_absent~ : Bool = false,
) -> @property.PropertyList[QueryParam]? {
  if legacy_empty_absent &&
    self.legacy_urlencoded_absent &&
    self.urlencoded_value is Some(list) &&
    list.count() == 0 {
    None
  } else {
    self.urlencoded_value
  }
}

///|
pub fn RequestBody::formdata(
  self : RequestBody,
) -> @property.PropertyList[FormParam]? {
  self.formdata_value
}

///|
pub fn RequestBody::file(self : RequestBody) -> Json? {
  self.file_value
}

///|
pub fn RequestBody::graphql(self : RequestBody) -> Json? {
  match self.graphql_value {
    Some(Json::Object(members)) => {
      let selected : Map[String, Json] = Map([])
      for key in ["query", "operationName", "variables"] {
        match members.get(key) {
          Some(value) => selected.set(key, value)
          None => ()
        }
      }
      Some(Json::object(selected))
    }
    value => value
  }
}

///|
pub fn RequestBody::options(self : RequestBody) -> Json? {
  self.options_value
}

///|
pub fn RequestBody::disabled(self : RequestBody) -> Json? {
  self.disabled_value
}

///|
pub fn RequestBody::to_string(self : RequestBody) -> String {
  match self.mode_value {
    Some("urlencoded") =>
      match self.urlencoded_value {
        Some(list) => QueryParam::unparse(list.all())
        None => ""
      }
    Some("raw") =>
      match self.raw_value {
        Some(Json::String(text)) => text
        Some(value) => @variable.js_string(value)
        None => ""
      }
    _ => ""
  }
}

///|
pub fn RequestBody::is_empty(self : RequestBody) -> Bool {
  match self.mode_value {
    None => true
    Some("raw") =>
      match self.raw_value {
        Some(Json::String(text)) => text.length() == 0
        Some(Json::Null) | None => true
        _ => false
      }
    Some("urlencoded") =>
      match self.urlencoded_value {
        Some(list) => list.count() == 0
        None => true
      }
    Some("formdata") =>
      match self.formdata_value {
        Some(list) => list.count() == 0
        None => true
      }
    Some("file") =>
      match self.file_value {
        Some(Json::Object(members)) => {
          let src_present = match members.get("src") {
            Some(value) => @property.json_truthy(value)
            None => false
          }
          let content_present = match members.get("content") {
            Some(value) => @property.json_truthy(value)
            None => false
          }
          !(src_present || content_present)
        }
        _ => true
      }
    Some("graphql") =>
      match self.graphql_value {
        Some(Json::Object(members)) =>
          if self.graphql_provided {
            false
          } else {
            members.length() == 0
          }
        Some(Json::Null) | None => true
        _ => false
      }
    _ => true
  }
}

///|
pub fn RequestBody::to_json(self : RequestBody) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.base.to_json() {
    Json::Object(members) => members.each(fn(k, v) { fields.set(k, v) })
    _ => ()
  }
  match self.mode_value {
    Some(mode) => fields.set("mode", Json::string(mode))
    None => ()
  }
  match self.raw_value {
    Some(value) => fields.set("raw", value)
    None => ()
  }
  match self.mode_value {
    None =>
      match self.document_raw_value {
        Some(value) => fields.set("raw", value)
        None => ()
      }
    Some(_) => ()
  }
  match self.urlencoded_value {
    Some(list) => fields.set("urlencoded", list.to_json())
    None => ()
  }
  match self.formdata_value {
    Some(list) => fields.set("formdata", list.to_json())
    None => ()
  }
  match self.file_value {
    Some(Json::Object(members)) => {
      let copy : Map[String, Json] = Map([])
      members.each(fn(key, value) {
        if key != "content" ||
          !@property.json_truthy(value) ||
          value is Json::String(_) {
          copy.set(key, value)
        }
      })
      fields.set("file", Json::object(copy))
    }
    Some(value) => fields.set("file", value)
    None => ()
  }
  match self.graphql_value {
    Some(Json::Object(members)) => fields.set("graphql", Json::object(members))
    Some(value) => fields.set("graphql", value)
    None => ()
  }
  match self.options_value {
    Some(value) => fields.set("options", value)
    None => ()
  }
  match self.disabled_value {
    Some(value) => fields.set("disabled", value)
    None => ()
  }
  Json::object(fields)
}

///|
/// Strict SDK projection. A body without a mode is empty even when a document
/// preserves a raw sidecar; GraphQL extensions stay document-only.
pub fn RequestBody::to_sdk_json(self : RequestBody) -> Json {
  let fields : Map[String, Json] = Map([])
  match self.base.to_json() {
    Json::Object(members) =>
      match members.get("_") {
        Some(value) => fields.set("_", value)
        None => ()
      }
    _ => ()
  }
  match self.mode_value {
    Some(mode) => fields.set("mode", Json::string(mode))
    None => ()
  }
  match self.raw_value {
    Some(value) => fields.set("raw", value)
    None => ()
  }
  match self.urlencoded_value {
    Some(list) => fields.set("urlencoded", list.to_json())
    None => ()
  }
  match self.formdata_value {
    Some(list) => fields.set("formdata", list.to_json())
    None => ()
  }
  match self.file_value {
    Some(Json::Object(members)) => {
      let copy : Map[String, Json] = Map([])
      members.each(fn(key, value) {
        if key != "content" ||
          !@property.json_truthy(value) ||
          value is Json::String(_) {
          copy.set(key, value)
        }
      })
      fields.set("file", Json::object(copy))
    }
    Some(value) => fields.set("file", value)
    None => ()
  }
  match self.graphql_value {
    Some(Json::Object(members)) => {
      let selected : Map[String, Json] = Map([])
      for key in ["query", "operationName", "variables"] {
        match members.get(key) {
          Some(value) => selected.set(key, value)
          None => ()
        }
      }
      fields.set("graphql", Json::object(selected))
    }
    Some(value) => fields.set("graphql", value)
    None => ()
  }
  match self.options_value {
    Some(value) => fields.set("options", value)
    None => ()
  }
  match self.disabled_value {
    Some(value) => fields.set("disabled", value)
    None => ()
  }
  Json::object(fields)
}

///|
pub fn RequestBody::to_document_json(self : RequestBody) -> Json {
  match (self.to_json(), self.raw_null) {
    (Json::Object(fields), true) => {
      fields.set("raw", Json::null())
      Json::object(fields)
    }
    _ => self.to_json()
  }
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_event_listeners(
  _self,
  _name,
) {
  []
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_uid(self) {
  @property.PropertyOwner::owner_uid(self.base)
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_raw_parent(self) {
  self.base.raw_parent()
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_set_parent(
  self,
  parent,
) {
  @property.PropertyOwner::owner_set_parent(self.base, parent)
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_is_list(_self) {
  false
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_lookup(self, key) {
  match key {
    "mode" => self.mode_value.map(Json::string)
    "raw" => self.raw_value
    "urlencoded" => self.urlencoded_value.map(fn(list) { list.to_json() })
    "formdata" => self.formdata_value.map(fn(list) { list.to_json() })
    "file" => self.file_value
    "graphql" => self.graphql_value
    "options" => self.options_value
    "disabled" => self.disabled_value
    _ => None
  }
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_variables(_self) {
  None
}

///|
pub impl @property.PropertyOwner for RequestBody with fn owner_remove_member(
  _self,
  _target,
) {

}
